//
//  ShellLineForwarding.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Splits a byte stream that arrives in arbitrary chunks into lines and keeps the ones a ``ShellLineFilter``
//  admits — byte for byte, terminator included, so an admitted line reaches the consumer exactly as the
//  producer wrote it. Pure (no I/O), so the splitting is unit-tested apart from any process.
//

import Foundation

/// The stateful splitter behind `Shell.pipe(…lineFilter:)` and `Shell.run(…inputLineFilter:)`.
public struct ShellLineForwarding: Sendable {
    private var filter: any ShellLineFilter
    /// The bytes of a line whose terminator has not arrived yet.
    private var pending = Data()

    public init(filter: any ShellLineFilter) {
        self.filter = filter
    }

    /// The line's text for the filter: UTF-8 without a trailing `\r`. A line that is not valid UTF-8 is
    /// handed over as empty text — the filter still decides it, and its bytes are forwarded unchanged if
    /// admitted.
    static func text(of line: Data.SubSequence) -> String {
        let text = String(bytes: line, encoding: .utf8) ?? ""
        return text.hasSuffix("\r") ? String(text.dropLast()) : text
    }

    /// The admitted complete lines of `chunk` (with what an earlier chunk left pending in front), each with
    /// its `\n`. A trailing partial line is held until a later chunk or ``admittedRemainder()`` ends it.
    public mutating func admitted(from chunk: Data) -> Data {
        pending.append(chunk)
        var admitted = Data()
        var lineStart = pending.startIndex
        while let newline = pending[lineStart...].firstIndex(of: UInt8(ascii: "\n")) {
            let line = pending[lineStart ..< newline]
            if filter.admits(Self.text(of: line)) {
                admitted.append(pending[lineStart ... newline])
            }
            lineStart = pending.index(after: newline)
        }
        pending = Data(pending[lineStart...])
        return admitted
    }

    /// The last line, when the stream ended without a terminator: admitted or not, as any other line.
    public mutating func admittedRemainder() -> Data {
        defer { pending = Data() }
        guard !pending.isEmpty, filter.admits(Self.text(of: pending[...])) else {
            return Data()
        }
        return pending
    }

    /// Every admitted line of a whole input at once — the two calls above, for input already in memory.
    public mutating func admittedLines(of data: Data) -> Data {
        admitted(from: data) + admittedRemainder()
    }
}
