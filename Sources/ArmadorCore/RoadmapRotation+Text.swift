//
//  RoadmapRotation+Text.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The texts a rotation writes. A chunk is, in order: the board's frontmatter (finished feature only), a title
//  naming the feature and the id, one line saying what it is, `## Done items`, `## Board at the finish`
//  (finished feature only, when the board held more than headings), then `## Log` with the narrative
//  verbatim. The archive README is a title, one line of explanation, and one list line per chunk.
//  A continuation's texts are in `RoadmapRotation+Continuation.swift`.
//

import Foundation

public extension RoadmapRotation {
    /// The heading the moved items sit under in a chunk; ``RoadmapArchiveFolder`` counts done items
    /// under it.
    static let itemsHeading = "## Done items"

    /// The heading of the log narrative in a chunk.
    static let logHeading = "## Log"

    /// The anchor of ``logHeading``, where a link to a removed `<board>.log.md` is re-pointed.
    static let logAnchor = "log"

    /// The heading of the rest of a finished board's text in its last chunk.
    static let leftoverHeading = "## Board at the finish"

    /// The suffix a continuation adds to each of its section headings, keeping their anchors apart
    /// from the first close-out's.
    static func continuedSuffix(date: String) -> String {
        " — continued \(date)"
    }

    /// Whether `line` opens a section of done items: ``itemsHeading``, or a continuation's.
    static func isItemsHeading(_ line: Substring) -> Bool {
        line == itemsHeading || line.hasPrefix(itemsHeading + continuedSuffix(date: ""))
    }

    /// `](archive/<board>/README.md)` — what marks a board as already linked to its archive.
    static func archiveLinkTarget(board: String) -> String {
        "](\(readmePath(board: board)))"
    }

    /// The line a board carries under its title, pointing at its archive index.
    static func archiveLink(board: String) -> String {
        "Archive: [`archive/\(board)/`](\(readmePath(board: board))) — the done items and log of every merged branch."
    }

    /// The README line for one chunk: `- [<id>](<id>.md) — <date> — <n> item(s)`, with
    /// `, continued <date>` after the first date once the chunk is continued, plus
    /// ` — the feature finished` for the last one.
    static func readmeLine(id: String, date: String, continuedOn: String? = nil, items: Int, finished: Bool) -> String {
        let noun = items == 1 ? "item" : "items"
        let dates = continuedOn.map { "\(date), continued \($0)" } ?? date
        let tail = finished ? " — the feature finished" : ""
        return "\(readmeLinePrefix(id: id))\(dates) — \(items) \(noun)\(tail)"
    }

    /// `- [<id>](<id>.md) — `, how a README line for the chunk of `id` starts.
    static func readmeLinePrefix(id: String) -> String {
        "- [\(id)](\(id).md) — "
    }

    /// `existing` with `line` appended, or a new README — title, explanation, then `line`.
    static func readme(existing: String?, feature: String, board: String, line: String) -> String {
        guard let existing else {
            return [
                "# \(feature) — archive",
                "",
                "The frozen history of the `\(board)` roadmap board: one chunk per merged branch, oldest first.",
                "",
                line,
                ""
            ].joined(separator: "\n")
        }
        let trimmed = RoadmapLogSplit.trimmingTrailingBlanks(lines(of: existing)[...])
        return (trimmed + [Substring(line), ""]).joined(separator: "\n")
    }

    /// A chunk's opening lines: the `frontmatter` when there is one, the title naming the feature and
    /// the id, and the line saying what the chunk is.
    static func chunkHeading(feature: String, id: String, date: String, frontmatter: [Substring]) -> [Substring] {
        var text: [Substring] = frontmatter
        if !frontmatter.isEmpty {
            text.append("")
        }
        return text + [
            "# \(feature) — \(id)",
            "",
            "Frozen at the close-out of \(id) on \(date): what the board and its log held for that branch. Never edited."
        ]
    }

    /// The chunk's text: `heading`, then the moved items, a finished board's `leftover` and the log.
    static func chunk(heading: [Substring], items: [Substring], leftover: [Substring], log: [Substring]) -> String {
        var text = heading + ["", Substring(itemsHeading), ""]
        text += items.isEmpty ? ["None."] : items
        if !leftover.isEmpty {
            text += ["", Substring(leftoverHeading), ""] + leftover
        }
        text += ["", Substring(logHeading), ""]
        text += log.isEmpty ? ["None."] : log
        text.append("")
        return text.joined(separator: "\n")
    }

    /// What a finished board holds besides its moved items: the body without its title and archive
    /// link, blank lines trimmed at both ends; empty when that is only blank lines and headings.
    static func leftover(_ kept: [Substring], from bodyStart: Int, board: String) -> [Substring] {
        let target = archiveLinkTarget(board: board)
        var body = Array(kept[min(bodyStart, kept.count)...])
        if let title = body.firstIndex(where: { $0.hasPrefix("# ") }) {
            body.remove(at: title)
        }
        body.removeAll { $0.contains(target) }
        let fenced = RoadmapDoneItems.fencedLines(body)
        let substantive = body.indices.contains { index in
            let line = body[index]
            return fenced[index] || !(RoadmapDoneItems.isBlank(line) || line.hasPrefix("#"))
        }
        guard substantive else {
            return []
        }
        let start = body.firstIndex { !RoadmapDoneItems.isBlank($0) } ?? body.count
        return RoadmapLogSplit.trimmingTrailingBlanks(body[start...])
    }
}
