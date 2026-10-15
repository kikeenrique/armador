//
//  RoadmapReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Everything `armador roadmap` knows, computed from the board files' names and texts — no I/O, so
//  the whole view is unit-testable from inline fixtures. The roadmap is a FOLDER, one file per
//  feature, so branches never collide on a shared file; this is the generated view over it.
//
//  File contract: `documentation/roadmap/<feature>.md` is an active board, `archive/<feature>.md` a
//  shipped one, and `<feature>.log.md` is the prose changelog beside a board, never read here. The
//  warnings, in order: an unknown `depends_on`, an active board with no open item left, a dependency
//  cycle, then every open item of an ACTIVE board without a valid state tag. Archived boards are
//  frozen history, so their items are counted but never tag-checked.
//

import Foundation

/// The roadmap view: active and shipped boards, their dependency order, and the warnings.
public struct RoadmapReport: Equatable, Sendable {
    /// Active boards, in file-name order.
    public let active: [RoadmapBoard]
    /// Archived boards, in file-name order.
    public let shipped: [RoadmapBoard]
    /// The dependency order over every board.
    public let order: RoadmapDependencyOrder
    /// Each warning's text, without the list bullet.
    public let warnings: [String]

    /// Whether any warning names an open item's missing or unknown tag.
    public var hasTagWarnings: Bool {
        active.contains { board in board.openItems.contains { $0.state == nil } }
    }

    /// Build the report from each folder's files, keyed by file name; names that do not end in `.md`,
    /// and `*.log.md` changelogs, are ignored.
    public init(activeFiles: [String: String], shippedFiles: [String: String]) {
        active = Self.boards(activeFiles, shipped: false)
        shipped = Self.boards(shippedFiles, shipped: true)
        let all = active + shipped
        order = RoadmapDependencyOrder(boards: all)

        let known = Set(all.map(\.slug))
        var warnings: [String] = []
        for board in all {
            for dependency in board.dependsOn where !known.contains(dependency) {
                warnings.append("\(board.slug): depends_on unknown feature '\(dependency)'")
            }
        }
        for board in active where board.status == .doneUnarchived {
            warnings.append("\(board.slug): no pending tasks left but not archived — move to archive/?")
        }
        if order.hasCycle {
            warnings.append("dependency cycle among: " + order.cycle.joined(separator: ", "))
        }
        for board in active {
            for item in board.openItems where item.state == nil {
                warnings.append(Self.tagWarning(board: board, item: item))
            }
        }
        self.warnings = warnings
    }

    /// `<slug>:<line>: <problem> — <headline>`, the headline truncated so the printed bullet line
    /// (`  - ` + this) stays within ``RoadmapHeadline/lineWidth``.
    static func tagWarning(board: RoadmapBoard, item: RoadmapOpenItem) -> String {
        let problem = if let tag = item.tag {
            "unknown state tag `\(tag)`"
        } else {
            "open item has no state tag"
        }
        let prefix = "\(board.slug):\(item.line): \(problem) — "
        let room = RoadmapHeadline.lineWidth - 4 - prefix.count
        return prefix + RoadmapHeadline.truncate(item.headline, to: max(room, 1))
    }

    /// Parse the `.md` boards of one folder, sorted by file name in code-point order.
    private static func boards(_ files: [String: String], shipped: Bool) -> [RoadmapBoard] {
        files.keys
            .filter { $0.hasSuffix(".md") && !$0.hasSuffix(".log.md") }
            .sorted(by: RoadmapDependencyOrder.precedes)
            .map { name in
                RoadmapBoard.parse(slug: String(name.dropLast(".md".count)), text: files[name] ?? "", shipped: shipped)
            }
    }

    /// The board with `slug`, an archived one winning over an active one of the same name.
    public func board(_ slug: String) -> RoadmapBoard? {
        shipped.first { $0.slug == slug } ?? active.first { $0.slug == slug }
    }
}
