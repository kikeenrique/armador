//
//  ShellLineForwarding.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Splits a byte stream that arrives in arbitrary chunks into lines and keeps the ones a ``ShellLineFilter``
//  admits — byte for byte, terminator included, so an admitted line reaches the consumer exactly as the
//  producer wrote it, unless the filter rewrites its text (``ShellLineFilter/replacement(for:)``), when the
//  rewritten text goes on with the line's own terminator. Pure (no I/O), so the splitting is unit-tested
//  apart from any process.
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
            let text = Self.text(of: pending[lineStart ..< newline])
            if filter.admits(text) {
                admitted.append(forwarded(pending[lineStart ... newline], text: text))
            }
            lineStart = pending.index(after: newline)
        }
        pending = Data(pending[lineStart...])
        return admitted
    }

    /// The last line, when the stream ended without a terminator: admitted or not, as any other line.
    public mutating func admittedRemainder() -> Data {
        defer { pending = Data() }
        let text = Self.text(of: pending[...])
        guard !pending.isEmpty, filter.admits(text) else {
            return Data()
        }
        return forwarded(pending[...], text: text)
    }

    /// The bytes forwarded for an admitted `line` (terminator included) whose text is `text`: the line
    /// unchanged, or the filter's ``ShellLineFilter/replacement(for:)`` followed by the line's own
    /// terminator (`\r\n`, `\n`, `\r` or none). A line that is not valid UTF-8 — `text` then does not
    /// account for its bytes — is never rewritten.
    func forwarded(_ line: Data.SubSequence, text: String) -> Data {
        let terminator = line.dropFirst(text.utf8.count)
        guard terminator.allSatisfy({ $0 == UInt8(ascii: "\r") || $0 == UInt8(ascii: "\n") }),
              let replacement = filter.replacement(for: text) else {
            return Data(line)
        }
        return Data(replacement.utf8) + terminator
    }

    /// Every admitted line of a whole input at once — the two calls above, for input already in memory.
    public mutating func admittedLines(of data: Data) -> Data {
        admitted(from: data) + admittedRemainder()
    }
}
