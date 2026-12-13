//
//  MarkdownUnmatchedDelimiter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A delimiter run (or the part of one) that CommonMark's pass left without a partner.
struct MarkdownUnmatchedDelimiter {
    let marker: String
    /// The 0-based source line.
    let line: Int
    /// The 1-based column, in Unicode scalars.
    let column: Int

    /// The finding's message.
    var message: String {
        if marker.hasPrefix("`") {
            return "unmatched backtick run (length \(marker.count)) at column \(column) — no " +
                "closing run of that length in its paragraph; Xcode may open a code span there"
        }
        return "unmatched `\(marker)` at column \(column) — no partner in its paragraph; " +
            "Xcode may pair it with a later marker"
    }
}
