//
//  RoadmapReport+Notices.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The notices block the board view ends with: a live board past ``RoadmapReport/liveBoardLineBudget``
//  lines, or holding a done item a rotation would move, is due a rotation at its branch's close-out.
//  A notice is advice, not a finding — unlike a warning it never changes the exit code.
//

import Foundation

public extension RoadmapReport {
    /// The notices block, or no lines at all.
    var noticeLines: [String] {
        guard !notices.isEmpty else {
            return []
        }
        return ["", "ℹ  NOTICES  (advice; never fails the run)"] + notices.map { "  - " + $0 }
    }

    /// `<slug>: <n> lines (budget 150), <k> done items — rotate at close-out: armador roadmap rotate
    /// <slug> <id>`, or `nil` when the board is within budget and holds no movable done item. The id
    /// is the one in the board's `branch`, or `<id>` when it names none.
    internal static func notice(board: RoadmapBoard, text: String) -> String? {
        let lines = lineCount(text)
        let done = RoadmapDoneItems.count(in: text)
        var reasons: [String] = []
        if lines > liveBoardLineBudget {
            reasons.append("\(lines) lines (budget \(liveBoardLineBudget))")
        }
        if done > 0 {
            reasons.append("\(done) done \(done == 1 ? "item" : "items")")
        }
        guard !reasons.isEmpty else {
            return nil
        }
        let id = RoadmapBranchId.find(inBranch: board.branch) ?? "<id>"
        return "\(board.slug): " + reasons.joined(separator: ", ")
            + " — rotate at close-out: armador roadmap rotate \(board.slug) \(id)"
    }

    /// The number of lines in `text`, as `wc -l` counts them plus an unterminated last line.
    internal static func lineCount(_ text: String) -> Int {
        let newlines = text.reduce(0) { $1 == "\n" || $1 == "\r\n" ? $0 + 1 : $0 }
        let terminated = text.isEmpty || text.last == "\n" || text.last == "\r\n"
        return newlines + (terminated ? 0 : 1)
    }
}
