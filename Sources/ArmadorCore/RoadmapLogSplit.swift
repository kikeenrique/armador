//
//  RoadmapLogSplit.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A board's `<board>.log.md` split into the preamble a rotation keeps — frontmatter, title and any
/// lines before the first `## ` heading outside a fenced block — and the narrative body it moves.
struct RoadmapLogSplit: Equatable {
    /// The lines kept, trailing blank lines dropped.
    let preamble: [Substring]
    /// The lines moved, from the first `## ` heading on, trailing blank lines dropped; empty when the
    /// log has no such heading.
    let body: [Substring]
    /// The number of `## ` headings in the body outside fenced blocks.
    let sections: Int

    init(text: String) {
        let lines = RoadmapRotation.lines(of: text)
        let fenced = RoadmapDoneItems.fencedLines(lines)
        let start = RoadmapFrontmatter.parse(lines: lines).bodyStart
        let split = (start ..< lines.count).first { !fenced[$0] && lines[$0].hasPrefix("## ") }
        preamble = Self.trimmingTrailingBlanks(lines[..<(split ?? lines.count)])
        body = split.map { Self.trimmingTrailingBlanks(lines[$0...]) } ?? []
        sections = split.map { first in
            (first ..< lines.count).filter { !fenced[$0] && lines[$0].hasPrefix("## ") }.count
        } ?? 0
    }

    /// `lines` without the blank lines at their end.
    static func trimmingTrailingBlanks(_ lines: ArraySlice<Substring>) -> [Substring] {
        var result = Array(lines)
        while let last = result.last, RoadmapDoneItems.isBlank(last) {
            result.removeLast()
        }
        return result
    }

    /// The log's text after the move: the preamble and one final newline; `original` unchanged when
    /// there is no body to move.
    func keptText(original: String) -> String {
        body.isEmpty ? original : preamble.joined(separator: "\n") + "\n"
    }
}
