//
//  RoadmapReport+Warnings.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The warnings block both views end with: a blank line, `⚠  WARNINGS`, one `  - ` bullet per
//  warning, and — when an open item's tag is missing or unknown — one line naming the tag set and
//  the rule's home. Empty when there is nothing to warn about; any warning makes the command exit 1.
//

import Foundation

public extension RoadmapReport {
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
        return lines
    }
}
