//
//  RoadmapRotation+Summary.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public extension RoadmapRotation {
    /// What the rotation does, one line per file it touches, as `armador roadmap rotate` prints it —
    /// the same lines for a dry run, whose header says nothing is written.
    func summaryLines(dryRun: Bool) -> [String] {
        let header = "roadmap rotate \(board) \(id)" + (dryRun ? "  (dry run — nothing written)" : "")
        let itemNoun = itemsMoved == 1 ? "item" : "items"
        let openNoun = openItemsLeft == 1 ? "item stays" : "items stay"
        let sectionNoun = logSectionsMoved == 1 ? "section" : "sections"
        var lines = [header]
        lines.append("  board   \(board).md: \(itemsMoved) done \(itemNoun) move out; \(openItemsLeft) open \(openNoun)")
        if logLinesMoved > 0 {
            let moved = "\(logSectionsMoved) \(sectionNoun) (\(logLinesMoved) lines)"
            lines.append("  log     \(board).log.md: \(moved) move out; its title stays")
        } else {
            lines.append(hasLog ? "  log     \(board).log.md: no narrative to move" : "  log     \(board) has no log")
        }
        lines.append("  chunk   write \(chunkPath)")
        lines.append("  index   \(readmeCreated ? "create" : "append to") \(readmePath): \(readmeLine)")
        if finished {
            let files = hasLog ? "\(board).md and \(board).log.md" : "\(board).md"
            lines.append("  remove  \(files) — no open item is left, so the feature is finished "
                + "and its whole history is archive/\(board)/")
        } else if linkInserted {
            lines.append("  link    add under \(board).md's title: \(Self.archiveLink(board: board))")
        } else {
            lines.append("  link    \(board).md already links archive/\(board)/README.md")
        }
        return lines
    }
}
