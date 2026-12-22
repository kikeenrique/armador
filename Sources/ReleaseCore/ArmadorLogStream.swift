//
//  ArmadorLogStream.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where an ``ArmadorLogHandler`` writes.
///
/// A line's stream is chosen by the logger it goes through (``ArmadorLog/output`` or
/// ``ArmadorLog/diagnostics``), never by its level: many stderr lines are plain progress
/// (`→ xcrun simctl …`, `▶ machine: …`).
public enum ArmadorLogStream: String, CaseIterable, Sendable {
    /// Standard output.
    case standardOutput = "armador.stdout"
    /// Standard error.
    case standardError = "armador.stderr"

    /// The logger label that selects this stream in ``ArmadorLog/bootstrap()``'s factory.
    public var label: String {
        rawValue
    }

    /// Writes already-rendered text, newline included, to the real stream.
    ///
    /// stdout goes through `print`, i.e. C stdio, so it shares the line buffering armador's `main()`
    /// sets up and interleaves in order with the raw `print`s (JSON, TSV, a single value); stderr goes
    /// through `FileHandle.standardError`. Text a stream no longer takes, because its reader has gone, is
    /// dropped: the command goes on to its own exit code.
    @Sendable
    public static func write(_ stream: Self, _ text: String) {
        switch stream {
        case .standardOutput:
            print(text, terminator: "")
        case .standardError:
            write(Data(text.utf8), to: .standardError)
        }
    }

    /// Writes `data` to `handle`, dropping what it no longer takes. `write(contentsOf:)`, because the older
    /// `write(_:)` crashes the process on a failed write.
    static func write(_ data: Data, to handle: FileHandle) {
        try? handle.write(contentsOf: data)
    }
}
