//
//  ArmadorLogHandlerTests.swift
//  Armador · ReleaseCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Logging
import Testing
@testable import ReleaseCore

@Suite("ArmadorLogHandler")
struct ArmadorLogHandlerTests {
    /// One stream's captured bytes. Lock-guarded because the handler's writer is a `@Sendable` sink;
    /// the lock is what makes `@unchecked Sendable` true here.
    final class TextSink: @unchecked Sendable {
        private let lock = NSLock()
        private var buffer = Data()

        var data: Data {
            lock.lock()
            defer { lock.unlock() }
            return buffer
        }

        func append(_ data: Data) {
            lock.lock()
            defer { lock.unlock() }
            buffer.append(data)
        }
    }

    /// 2026-09-28T12:29:26Z — a fixed instant, so every expected line is exact.
    private static let instant = Date(timeIntervalSince1970: 1_790_598_566)

    /// A logger whose handler writes into per-stream collectors instead of the real streams.
    private func capturingLogger(stream: ArmadorLogStream,
                                 standardOutput: TextSink,
                                 standardError: TextSink) -> Logger {
        Logger(label: stream.label) { _ in
            ArmadorLogHandler(stream: stream, clock: { Self.instant }, writer: { target, text in
                switch target {
                case .standardOutput:
                    standardOutput.append(Data(text.utf8))
                case .standardError:
                    standardError.append(Data(text.utf8))
                }
            })
        }
    }

    private func text(_ collector: TextSink) -> String {
        String(data: collector.data, encoding: .utf8) ?? ""
    }

    @Test("an info line is the UTC ISO-8601 timestamp, one space, then the message unchanged")
    func infoLine() {
        // Given/When: an ordinary status line rendered at a known instant.
        let line = ArmadorLogHandler.render(level: .info, message: "✓ build OK: ios ExampleApp", date: Self.instant)

        // Then: second precision, `Z` for UTC, no level word, one trailing newline.
        #expect(line == "2026-09-28T12:29:26Z ✓ build OK: ios ExampleApp\n")
    }

    @Test("only warning, error and critical carry a level word", arguments: [
        (Logger.Level.trace, ""),
        (.debug, ""),
        (.info, ""),
        (.notice, ""),
        (.warning, "warning: "),
        (.error, "error: "),
        (.critical, "critical: ")
    ])
    func levelWord(level: Logger.Level, word: String) {
        // Given/When: the same message rendered at each level.
        let line = ArmadorLogHandler.render(level: level, message: "msg", date: Self.instant)

        // Then: the word sits between the timestamp and the message, and only from `warning` up.
        #expect(line == "2026-09-28T12:29:26Z \(word)msg\n", "level \(level)")
    }

    @Test("every non-empty line of a multi-line message is prefixed, and blank lines stay blank")
    func multiLine() {
        // Given: a message that opens with a blank line and holds an aligned block, the shape of
        // `release-all`'s closing note and of `armador machine`'s report.
        let message = "\n✓ staged\n  Next:\n    git push"

        // When: it is rendered as a warning.
        let rendered = ArmadorLogHandler.render(level: .warning, message: message, date: Self.instant)

        // Then: the fixed-width prefix keeps the block aligned, and the leading blank line is bare.
        let prefix = "2026-09-28T12:29:26Z warning: "
        #expect(rendered == "\n\(prefix)✓ staged\n\(prefix)  Next:\n\(prefix)    git push\n")
    }

    @Test("the timestamp is UTC whatever the process time zone, at second precision")
    func timestampIsUTC() {
        // Given: an instant with a fractional second.
        let date = Self.instant.addingTimeInterval(0.75)

        // When/Then: the fraction is dropped and the zone is `Z`, not the host's offset.
        #expect(ArmadorLogHandler.timestamp(date) == "2026-09-28T12:29:26Z")
    }

    @Test("a logger writes to its handler's stream at every level — the level never moves a line")
    func streamRouting() {
        // Given: one logger per stream, both writing into collectors.
        let standardOutput = TextSink()
        let standardError = TextSink()
        let output = capturingLogger(stream: .standardOutput, standardOutput: standardOutput, standardError: standardError)
        let diagnostics = capturingLogger(stream: .standardError,
                                          standardOutput: standardOutput,
                                          standardError: standardError)

        // When: a warning goes to the stdout logger and an info line to the stderr one — the two
        // combinations a level-based router would get wrong.
        output.warning("⚠︎ on stdout")
        diagnostics.info("→ xcrun simctl list")

        // Then: each line lands on its logger's stream.
        #expect(text(standardOutput) == "2026-09-28T12:29:26Z warning: ⚠︎ on stdout\n")
        #expect(text(standardError) == "2026-09-28T12:29:26Z → xcrun simctl list\n")
    }

    @Test("the default level is info: debug and trace are dropped")
    func defaultLevel() {
        // Given: a stdout logger at the handler's default level.
        let standardOutput = TextSink()
        let logger = capturingLogger(stream: .standardOutput, standardOutput: standardOutput, standardError: TextSink())

        // When: one line below and one at the default level. The messages are the handler's input
        // under test, not diagnostics, so the log prefix rule does not apply to them.
        // swiftlint:disable:next logger_message_prefix
        logger.debug("hidden")
        logger.trace("hidden")
        // swiftlint:disable:next logger_message_prefix
        logger.info("shown")

        // Then: only the info line is written.
        #expect(text(standardOutput) == "2026-09-28T12:29:26Z shown\n")
    }

    @Test("metadata is appended as sorted key=value pairs")
    func metadata() {
        // Given: a stderr logger carrying handler metadata.
        let standardError = TextSink()
        var logger = capturingLogger(stream: .standardError, standardOutput: TextSink(), standardError: standardError)
        logger[metadataKey: "b"] = "2"

        // When: a line adds its own metadata; its message is the handler's input, not a diagnostic.
        // swiftlint:disable:next logger_message_prefix
        logger.info("line", metadata: ["a": "1"])

        // Then: both pairs follow the message, sorted by key.
        #expect(text(standardError) == "2026-09-28T12:29:26Z line a=1 b=2\n")
    }

    @Test("each stream's logger label selects that stream, and an unknown label selects none")
    func labels() {
        // Given/When/Then: the labels `ArmadorLog.bootstrap()`'s factory maps back to a stream; any
        // other label (a library's) falls through to stderr there.
        #expect(ArmadorLogStream(rawValue: ArmadorLogStream.standardOutput.label) == .standardOutput)
        #expect(ArmadorLogStream(rawValue: ArmadorLogStream.standardError.label) == .standardError)
        #expect(ArmadorLogStream(rawValue: "com.example.library") == nil)
        #expect(ArmadorLog.output.label == ArmadorLogStream.standardOutput.label)
        #expect(ArmadorLog.diagnostics.label == ArmadorLogStream.standardError.label)
    }
}
