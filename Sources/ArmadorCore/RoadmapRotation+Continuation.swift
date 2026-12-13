//
//  RoadmapRotation+Continuation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A continuation is what a rotation appends to the chunk of a board reopened under the same id:
//  `## Continued — <date>` with one line saying what it is, then `## Done items — continued <date>`,
//  `## Board at the finish — continued <date>` (finished feature only, when the board held more than
//  headings) and `## Log — continued <date>`, each holding what the first close-out's section of
//  that name holds. The headings stay at the chunk's one level because the log narrative under them
//  opens its own `## ` sections. The chunk's earlier text is kept byte for byte; only when the
//  continuation finishes the feature and the chunk has no frontmatter does the board's frontmatter
//  go on top, where ``RoadmapArchiveFolder`` reads a finished feature's.
//

import Foundation

public extension RoadmapRotation {
    /// Whether `chunk` is a rotation chunk for `id` that a rotation can continue: its title ends in
    /// ` — <id>`, and it has the done-items and log headings a rotation writes.
    static func isContinuable(_ chunk: String, id: String) -> Bool {
        let lines = Self.lines(of: chunk)
        let bodyStart = RoadmapFrontmatter.parse(lines: lines).bodyStart
        guard let title = lines[bodyStart...].first(where: { $0.hasPrefix("# ") }), title.hasSuffix(" — \(id)") else {
            return false
        }
        return lines.contains { $0 == itemsHeading } && lines.contains { $0 == logHeading }
    }

    /// `existing` with `sections` appended, from ``continuationSections(id:date:items:leftover:log:)``.
    /// `frontmatter` goes on top only when `existing` has none.
    static func continuation(of existing: String, frontmatter: [Substring], sections: [Substring]) -> String {
        let earlier = lines(of: existing)
        let hasFrontmatter = RoadmapFrontmatter.parse(lines: earlier).bodyStart > 0
        var text: [Substring] = hasFrontmatter || frontmatter.isEmpty ? [] : frontmatter + [""]
        text += RoadmapLogSplit.trimmingTrailingBlanks(earlier[...])
        return (text + sections).joined(separator: "\n")
    }

    /// A continuation for `id` on `date`, opening with a blank line and ending in one: the moved
    /// `items`, a finished board's `leftover` and the `log` narrative.
    static func continuationSections(id: String,
                                     date: String,
                                     items: [Substring],
                                     leftover: [Substring],
                                     log: [Substring]) -> [Substring] {
        let suffix = continuedSuffix(date: date)
        var text: [Substring] = [
            "",
            Substring("## Continued — \(date)"),
            "",
            Substring("Reopened under \(id) and frozen again at its close-out on \(date): what the board and its log "
                + "held since the text above. Never edited.")
        ]
        text += ["", Substring(itemsHeading + suffix), ""]
        text += items.isEmpty ? ["None."] : items
        if !leftover.isEmpty {
            text += ["", Substring(leftoverHeading + suffix), ""] + leftover
        }
        text += ["", Substring(logHeading + suffix), ""]
        text += log.isEmpty ? ["None."] : log
        text.append("")
        return text
    }

    /// The done items a chunk records, counted as a rotation counts the ones it moves: a nested done
    /// item rides with its parent. Only the sections under ``isItemsHeading(_:)`` count.
    static func itemCount(chunk: String) -> Int {
        let lines = Self.lines(of: chunk)
        return RoadmapArchiveFolder.itemSections(lines).reduce(0) { count, section in
            count + RoadmapDoneItems.blocks(in: Array(lines[section]), from: 0).count
        }
    }

    /// The first date on the README line for `id`, or `nil` when `readme` has no such line.
    static func firstDate(of id: String, in readme: String?) -> String? {
        let prefix = readmeLinePrefix(id: id)
        guard let readme, let line = lines(of: readme).first(where: { $0.hasPrefix(prefix) }) else {
            return nil
        }
        let date = line.dropFirst(prefix.count).prefix { $0 != "," && $0 != " " }
        return date.isEmpty ? nil : String(date)
    }

    /// `existing` with its line for `id` replaced by `line`, ending in one newline.
    static func readme(existing: String, replacingLineOf id: String, with line: String) -> String {
        let prefix = readmeLinePrefix(id: id)
        let kept = RoadmapLogSplit.trimmingTrailingBlanks(lines(of: existing)[...])
        return (kept.map { $0.hasPrefix(prefix) ? Substring(line) : $0 } + [""]).joined(separator: "\n")
    }
}
