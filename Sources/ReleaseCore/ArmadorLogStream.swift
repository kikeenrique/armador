//
//  ArmadorLogStream.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The two streams armador's status lines go to. A line's stream is chosen by the LOGGER it is logged
//  through (``ArmadorLog/output`` or ``ArmadorLog/diagnostics``), never by its level: many stderr lines
//  are plain progress (`→ xcrun simctl …`, `▶ machine: …`), so routing warnings to stderr and
//  everything else to stdout would have moved them.
//

import Foundation

/// Where an ``ArmadorLogHandler`` writes.
public enum ArmadorLogStream: String, CaseIterable, Sendable {
    /// Standard output — what a `print` wrote before the migration to swift-log.
    case standardOutput = "armador.stdout"
    /// Standard error — what a `FileHandle.standardError.write` wrote before the migration.
    case standardError = "armador.stderr"

    /// The logger label that selects this stream in ``ArmadorLog/bootstrap()``'s factory.
    public var label: String {
        rawValue
    }

    /// Writes already-rendered text, newline included, to the real stream.
    ///
    /// stdout goes through `print`, i.e. C stdio, so it shares the line buffering armador's `main()`
    /// sets up and interleaves in order with the raw `print`s that stay (JSON, TSV, a single value);
    /// stderr goes through `FileHandle.standardError`, exactly as the lines did before.
    @Sendable
    public static func write(_ stream: Self, _ text: String) {
        switch stream {
        case .standardOutput:
            print(text, terminator: "")
        case .standardError:
            FileHandle.standardError.write(Data(text.utf8))
        }
    }
}
