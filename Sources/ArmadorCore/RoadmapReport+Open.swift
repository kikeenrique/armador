//
//  RoadmapReport+Open.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The `--open` view: every open item of every active board, grouped by state tag in display order,
//  one line each — `  <slug>  <headline>`, slugs padded to one column and the line held to
//  ``RoadmapHeadline/lineWidth`` — then a total. Under an `owner` or a `blocked` item stand its labelled
//  lines, in the headlines' column and held to the same width. Items with no valid tag are listed last
//  under `untagged`, so nothing open is hidden while the warnings name each one by line.
//

import Foundation

public extension RoadmapReport {
    /// The `--open` view's lines, the notes and warnings blocks included when there are any.
    var openLines: [String] {
        var lines = Self.header(title: "OPEN ITEMS", folder: folder)
        let entries = active.flatMap { board in board.openItems.map { (slug: board.slug, item: $0) } }
        let slugWidth = entries.map(\.slug.unicodeScalars.count).max() ?? 0
        var groups: [(title: String, entries: [(slug: String, item: RoadmapOpenItem)])] = RoadmapItemState.allCases.map { state in
            ("\(state.rawValue) — \(state.meaning)", entries.filter { $0.item.state == state })
        }
        groups.append(("untagged — no valid state tag (see the warnings)", entries.filter { $0.item.state == nil }))
        for group in groups where !group.entries.isEmpty {
            lines.append("")
            lines.append("\(group.title)  (\(group.entries.count))")
            for entry in group.entries {
                let slug = Self.pad(entry.slug, to: slugWidth)
                let room = RoadmapHeadline.lineWidth - 2 - slugWidth - 2
                lines.append("  \(slug)  \(RoadmapHeadline.truncate(entry.item.headline, to: max(room, 1)))")
                let indent = String(repeating: " ", count: 2 + slugWidth + 2)
                lines += entry.item.labelledLines.map { line in
                    indent + RoadmapHeadline.truncate("\(line.label.rawValue) \(line.text)", to: max(room, 1))
                }
            }
        }
        let boards = Set(entries.map(\.slug)).count
        lines.append("")
        let items = entries.count == 1 ? "item" : "items"
        let boardNoun = boards == 1 ? "board" : "boards"
        lines.append("\(entries.count) open \(items) on \(boards) active \(boardNoun)")
        return lines + noteLines + warningLines
    }
}
