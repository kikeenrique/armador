//
//  LogStallDetector+LastLine.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension LogStallDetector {
    /// How many bytes from the end of the log are read for its last line.
    public static let tailLength = 4096

    /// The longest last line an alert quotes; a longer one is cut and ends in `…`.
    public static let lastLineLimit = 300

    /// The last non-blank line in `tail`, trimmed and cut to ``lastLineLimit``, or `nil` when it holds
    /// none or is not UTF-8. A tail that starts inside a character — the read cut it there — drops its
    /// first, partial line instead.
    public static func lastLine(inTail tail: Data) -> String? {
        let whole = String(bytes: tail, encoding: .utf8)
        let afterFirstLine = tail.firstIndex(of: UInt8(ascii: "\n")).flatMap {
            String(bytes: tail[tail.index(after: $0)...], encoding: .utf8)
        }
        guard let text = whole ?? afterFirstLine else {
            return nil
        }
        let line = text.split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .last { !$0.isEmpty }
        guard let line else {
            return nil
        }
        guard line.count > lastLineLimit else {
            return line
        }
        return String(line.prefix(lastLineLimit)) + "…"
    }
}
