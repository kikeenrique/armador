//
//  ShellLineFilterTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `ShellLineForwarding` (the pure splitter) and the two ways a `ShellLineFilter` is applied:
//  `Shell.pipe(…lineFilter:)` between two live processes, and `Shell.run(…inputLineFilter:)` over an input
//  file. The filter here is a test double that admits lines until one reads `STOP` (inclusive) — the shape
//  of armador's xcodebuild boundary, without ReleaseCore knowing xcodebuild — and a second double that
//  rewrites a word, the shape of armador's presigned-URL redaction.
//

import Foundation
import Testing
@testable import ReleaseCore

@Suite("Shell line filters")
struct ShellLineFilterTests {
    /// Admits every line up to and including the first `STOP`, then none.
    struct UntilStop: ShellLineFilter {
        var stopped = false
        mutating func admits(_ line: String) -> Bool {
            guard !stopped else {
                return false
            }
            stopped = line == "STOP"
            return true
        }
    }

    /// Admits every line and rewrites `secret` to `xxx`.
    struct Rewriting: ShellLineFilter {
        mutating func admits(_: String) -> Bool {
            true
        }

        func replacement(for line: String) -> String? {
            line.contains("secret") ? line.replacingOccurrences(of: "secret", with: "xxx") : nil
        }
    }

    // MARK: ShellLineForwarding

    @Test("lines split across chunks are reassembled and forwarded byte for byte, terminators included")
    func splitAcrossChunks() {
        // Given: a forwarding over the double, fed one line in three pieces and a CRLF line.
        var forwarding = ShellLineForwarding(filter: UntilStop())

        // When: the chunks arrive.
        let first = forwarding.admitted(from: Data("al".utf8))
        let second = forwarding.admitted(from: Data("pha\nbe".utf8))
        let third = forwarding.admitted(from: Data("ta\r\nSTOP\nafter\n".utf8))

        // Then: nothing is released before its terminator, and STOP is the last line through.
        #expect(first.isEmpty, "a partial line is held")
        #expect(second == Data("alpha\n".utf8))
        #expect(third == Data("beta\r\nSTOP\n".utf8))
    }

    @Test("a last line without a terminator is still decided, and refused once the filter has closed")
    func remainder() {
        // Given: two forwardings, one whose stream ends mid-line before STOP and one after it.
        var open = ShellLineForwarding(filter: UntilStop())
        var closed = ShellLineForwarding(filter: UntilStop())

        // When: each stream ends without a final newline.
        let openBody = open.admitted(from: Data("one\ntail".utf8))
        let openTail = open.admittedRemainder()
        let closedAll = closed.admittedLines(of: Data("STOP\ntail".utf8))

        // Then: the open stream passes its tail; the closed one does not.
        #expect(openBody + openTail == Data("one\ntail".utf8))
        #expect(closedAll == Data("STOP\n".utf8))
    }

    @Test("a rewritten line keeps its own terminator; other lines and non-UTF-8 lines pass byte for byte")
    func replacementKeepsTerminators() {
        // Given: a rewriting forwarding, and a stream of LF, CRLF, blank, non-UTF-8 and unterminated lines.
        var forwarding = ShellLineForwarding(filter: Rewriting())
        let invalid = Data([0xFF, 0xFE]) + Data("secret\n".utf8)
        let stream = Data("a secret\nplain\r\n\nsecret!\r\n".utf8) + invalid + Data("tail secret".utf8)

        // When: the whole stream is forwarded.
        let forwarded = forwarding.admittedLines(of: stream)

        // Then: only the UTF-8 lines carrying `secret` change, each ending exactly as it did.
        let expected = Data("a xxx\nplain\r\n\nxxx!\r\n".utf8) + invalid + Data("tail xxx".utf8)
        #expect(forwarded == expected)
    }

    // MARK: Shell.pipe / Shell.run

    @Test("pipe with a line filter: the consumer reads only the admitted lines, and the rest is printed nowhere")
    func pipeFilters() async throws {
        // Given / When: a producer printing past STOP, into a consumer that prints what it read.
        let output = try await Shell.pipe("printf",
                                          ["a\\nSTOP\\nhidden: warning\\n"],
                                          into: "cat",
                                          [],
                                          lineFilter: UntilStop(),
                                          echo: false)

        // Then: the line after STOP never reached the consumer.
        #expect(output == "a\nSTOP\n")
    }

    @Test("pipe with a line filter keeps pipefail: the producer's failure is still reported")
    func pipeFilterKeepsProducerVerdict() async {
        // Given / When: a producer exiting 2 after the boundary, into a succeeding consumer.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("sh",
                                 ["-c", "echo STOP; echo after; exit 2"],
                                 into: "cat",
                                 [],
                                 lineFilter: UntilStop(),
                                 echo: false)
        }

        // Then: the verdict is the producer's exit, whatever the filter dropped.
        #expect(error?.executable == "sh")
        #expect(error?.exitCode == 2)
        #expect(error?.output == "STOP\n")
    }

    @Test("pipe with a line filter: a producer that cannot launch still ends the consumer's input")
    func pipeFilterMissingProducer() async {
        // Given / When: a producer that does not exist.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.pipe("armador-no-such-program", [], into: "cat", [], lineFilter: UntilStop(), echo: false)
        }

        // Then: the pipe returns (the consumer saw end-of-file) with the producer's 127.
        #expect(error?.exitCode == 127)
    }

    @Test("run with an input line filter feeds only the admitted lines and leaves the file whole")
    func runFiltersInput() async throws {
        // Given: an input file with lines after STOP.
        let file = FileManager.default.temporaryDirectory.appendingPathComponent("shell-line-filter-\(UUID()).txt")
        let contents = "a\nSTOP\nafter\n"
        try contents.write(to: file, atomically: true, encoding: .utf8)
        defer {
            try? FileManager.default.removeItem(at: file)
        }

        // When: a command that echoes its stdin reads it through the filter.
        let output = try await Shell.run("cat", [], echo: false, stream: false, input: file, inputLineFilter: UntilStop())

        // Then: the command read up to STOP, and the file is unchanged.
        #expect(output == "a\nSTOP\n")
        #expect(try String(contentsOf: file, encoding: .utf8) == contents)
    }
}
