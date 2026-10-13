//
//  ArmadorLogHandler.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  armador's one swift-log handler. Every status line armador prints goes through it and reads
//
//      2026-09-28T12:29:26Z ✓ build OK: ios ExampleApp
//      2026-09-28T12:29:26Z warning: ⚠︎ results archive: …
//
//  — a UTC ISO-8601 timestamp at second precision, then the level word for `warning`, `error` and
//  `critical` only (info and notice are the ordinary case and carry none), then the message exactly as
//  it was printed before swift-log. A CI log line is thereby placed in time without the service's own
//  timestamps, and a warning or error can be grepped for.
//
//  A multi-line message gets the prefix on EVERY non-empty line, so an aligned `key: value` block or a
//  table stays aligned (the prefix is fixed-width); empty lines stay empty, so the blank line a message
//  opened with (`"\n── retain ──"`) is still a bare blank line in the log.
//
//  What never comes through here: output another program reads — JSON, TSV, a single value on stdout,
//  a child process's own bytes, files, the GitHub step summary (documentation/specs/build-and-commands.md
//  § armador output).
//

import Foundation
import Logging

/// Renders a swift-log event as one timestamped line per message line, on a fixed stream.
public struct ArmadorLogHandler: LogHandler {
    /// Receives the stream and the rendered text (trailing newline included). Injected by tests.
    public typealias Writer = @Sendable (ArmadorLogStream, String) -> Void

    /// The stream every event of this handler goes to.
    public let stream: ArmadorLogStream
    /// Events below this level are dropped. `.info` by default: `debug`/`trace` exist but no command
    /// logs at them yet.
    public var logLevel: Logger.Level
    /// Handler-wide metadata, appended to the message as sorted `key=value` pairs (armador logs none).
    public var metadata: Logger.Metadata = [:]

    let clock: @Sendable () -> Date
    let writer: Writer

    /// - Parameters:
    ///   - stream: where the lines go.
    ///   - logLevel: the lowest level written.
    ///   - clock: the time stamped on each line; the real clock by default.
    ///   - writer: the sink; ``ArmadorLogStream/write(_:_:)`` by default.
    public init(stream: ArmadorLogStream,
                logLevel: Logger.Level = .info,
                clock: @escaping @Sendable () -> Date = { Date() },
                writer: @escaping Writer = ArmadorLogStream.write) {
        self.stream = stream
        self.logLevel = logLevel
        self.clock = clock
        self.writer = writer
    }

    /// The text written for one message: each non-empty line prefixed with
    /// `<UTC ISO-8601 timestamp> [<level>: ]`, empty lines left empty, and a trailing newline.
    public static func render(level: Logger.Level, message: String, date: Date) -> String {
        let prefix = timestamp(date) + " " + (levelWord(level).map { "\($0): " } ?? "")
        return message
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.isEmpty ? "" : prefix + $0 }
            .joined(separator: "\n") + "\n"
    }

    /// `2026-09-28T12:29:26Z` — UTC, second precision. `Date.ISO8601FormatStyle` is swift-foundation's,
    /// so it exists on Linux too (the measures lane builds armador there).
    public static func timestamp(_ date: Date) -> String {
        date.formatted(Date.ISO8601FormatStyle(timeZone: .gmt))
    }

    /// The word a line carries for `level`, or `nil` for the levels that carry none (below `warning`).
    public static func levelWord(_ level: Logger.Level) -> String? {
        switch level {
        case .trace,
             .debug,
             .info,
             .notice:
            nil
        case .warning:
            "warning"
        case .error:
            "error"
        case .critical:
            "critical"
        }
    }

    /// Renders `event` and hands it to the writer. swift-log has already checked ``logLevel``.
    public func log(event: LogEvent) {
        let merged = metadata.merging(event.metadata ?? [:]) { _, new in new }
        let suffix = merged.isEmpty
            ? ""
            : " " + merged.sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }.joined(separator: " ")
        writer(stream, Self.render(level: event.level, message: "\(event.message)\(suffix)", date: clock()))
    }

    /// Handler metadata by key.
    public subscript(metadataKey key: String) -> Logger.Metadata.Value? {
        get { metadata[key] }
        set { metadata[key] = newValue }
    }
}
