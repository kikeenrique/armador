//
//  RoadmapReport+Board.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The board view `mise run roadmap` prints: active boards grouped by status, the shipped ones, then
//  the dependency order. Each active board's row ends with the counts of its open items per state
//  tag, in the tags' display order, non-zero ones only.
//

import Foundation

public extension RoadmapReport {
    /// The board view's lines, the notes and warnings blocks included when there are any.
    var boardLines: [String] {
        var lines = Self.header(title: "ROADMAP", folder: folder)
        let groups: [(RoadmapBoardStatus, String)] = [
            (.planned, "▫  Planned"),
            (.inProgress, "◐  In progress"),
            (.doneUnarchived, "⚠  Done — not archived")
        ]
        for (status, label) in groups {
            let group = active.filter { $0.status == status }
            guard !group.isEmpty else {
                continue
            }
            lines.append("")
            lines.append(label)
            lines += group.map(Self.row)
        }
        if !shipped.isEmpty {
            lines.append("")
            lines.append("✓  Shipped (archive/)")
            lines += shipped.map(Self.row)
        }
        lines.append("")
        lines.append("Dependency order")
        for (position, slug) in order.slugs.enumerated() {
            guard let board = board(slug) else {
                continue
            }
            let tail = board.dependsOn.isEmpty ? "" : "  ← needs " + board.dependsOn.joined(separator: ", ")
            lines.append("  \(position + 1). \(board.status.mark) \(board.feature)\(tail)")
        }
        return lines + noteLines + warningLines
    }

    /// The two header lines both views open with; `folder` is the one the boards were read from.
    internal static func header(title: String, folder: String) -> [String] {
        let name = folder.hasSuffix("/") ? folder : folder + "/"
        return ["\(title)  —  \(name)  (generated; edit the files, not this)", String(repeating: "=", count: 72)]
    }

    /// `  <feature padded to 44> <done>✓ <pending>▫   (<slug>)`, then the per-state counts of an
    /// active board's tagged open items.
    internal static func row(_ board: RoadmapBoard) -> String {
        let feature = pad(board.feature, to: 44)
        let done = rightAligned(board.done, to: 2)
        let pending = rightAligned(board.pending, to: 2)
        var row = "  \(feature) \(done)✓ \(pending)▫   (\(board.slug))"
        if !board.shipped {
            let counts = board.stateCounts
            let cells = RoadmapItemState.allCases.compactMap { state in
                counts[state].map { "\(state.rawValue) \($0)" }
            }
            if !cells.isEmpty {
                row += "   " + cells.joined(separator: " · ")
            }
        }
        return row
    }

    /// `text` padded with spaces to `width` Unicode scalars — the width rule the board's columns
    /// were laid out with; a longer text is kept whole.
    internal static func pad(_ text: String, to width: Int) -> String {
        let missing = width - text.unicodeScalars.count
        return missing > 0 ? text + String(repeating: " ", count: missing) : text
    }

    /// `number` right-aligned in `width` columns; a wider number is kept whole.
    internal static func rightAligned(_ number: Int, to width: Int) -> String {
        let text = String(number)
        let missing = width - text.count
        return missing > 0 ? String(repeating: " ", count: missing) + text : text
    }
}
