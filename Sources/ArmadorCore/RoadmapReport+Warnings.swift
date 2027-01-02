//
//  RoadmapReport+Warnings.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The two blocks both views end with. The notes: a blank line, `ℹ  NOTES` and one `  - ` bullet per
//  note; they do not change the exit status. Then the warnings: a blank line, `⚠  WARNINGS`, one `  - `
//  bullet per warning, and — when an open item's tag is missing or unknown — one line naming the tag set and
//  the rule's home, and likewise one line on the forms of `owner` and `blocked` items. Empty
//  when there is nothing to warn about; any warning makes the command exit 1.
//

import Foundation

public extension RoadmapReport {
    /// The notes block, or no lines at all.
    var noteLines: [String] {
        notes.isEmpty ? [] : ["", "ℹ  NOTES"] + notes.map { "  - " + $0 }
    }

    /// The warnings block, or no lines at all.
    var warningLines: [String] {
        guard !warnings.isEmpty else {
            return []
        }
        var lines = ["", "⚠  WARNINGS"]
        lines += warnings.map { "  - " + $0 }
        if hasTagWarnings {
            let tags = RoadmapItemState.allCases.map(\.rawValue).joined(separator: " · ")
            lines.append("  state tags: \(tags) — documentation/ways-of-working.md § Roadmap item states")
        }
        if hasFormWarnings {
            let owner = "owner items: a question ends with ?, any other is an action owed"
            let blocked = "blocked items: Waits on, Done when"
            lines.append("  \(owner); \(blocked) — .armador/wow.md § Docs")
        }
        return lines
    }
}
