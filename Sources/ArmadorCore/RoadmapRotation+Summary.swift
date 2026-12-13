//
//  RoadmapRotation+Summary.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension RoadmapRotation {
    /// What the rotation does, one line per file it touches, as `armador roadmap rotate` prints it —
    /// the same lines for a dry run, whose header says nothing is written. `inbound` are the links
    /// in other files the command re-points; they print after the chunk's and the README's own.
    func summaryLines(dryRun: Bool, inbound: [RoadmapInboundRewrite] = []) -> [String] {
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
        lines.append(continued
            ? "  chunk   continue \(chunkPath): append ## Continued — \(date); its earlier text stays"
            : "  chunk   write \(chunkPath)")
        let indexVerb = readmeCreated ? "create" : (readmeLineReplaced ? "replace \(id)'s line in" : "append to")
        lines.append("  index   \(indexVerb) \(readmePath): \(readmeLine)")
        if finished {
            let files = hasLog ? "\(board).md and \(board).log.md" : "\(board).md"
            lines.append("  remove  \(files) — no open item is left, so the feature is finished "
                + "and its whole history is archive/\(board)/")
        } else if linkInserted {
            lines.append("  link    add under \(board).md's title: \(Self.archiveLink(board: board))")
        } else {
            lines.append("  link    \(board).md already links archive/\(board)/README.md")
        }
        lines += (relinks + inbound).map(\.summaryLine)
        if finished, relinks.isEmpty, inbound.isEmpty {
            lines.append("  relink  no link names \(board).md or \(board).log.md")
        }
        return lines
    }
}
