//
//  RoadmapReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The roadmap view: active and shipped boards, their dependency order, the warnings and the notices.
///
/// Computed from the board files' names and texts with no I/O. `<feature>.md` under
/// `documentation/roadmap/` is an active board; a shipped one is a flat `archive/<feature>.md` or an
/// `archive/<feature>/` folder of rotated chunks whose live board is gone (``RoadmapArchiveFolder``);
/// a `<feature>.log.md` changelog is never read. Archived boards are frozen, so their items are
/// counted but never tag-checked. `specs/build-and-commands.md` § Style, docs, housekeeping.
public struct RoadmapReport: Equatable, Sendable {
    /// The lines a live board may hold before the notices ask for a rotation.
    public static let liveBoardLineBudget = 150

    /// Active boards, in file-name order; the done count includes the board's archived chunks.
    public let active: [RoadmapBoard]
    /// Archived boards, flat files and finished folders alike, in slug order.
    public let shipped: [RoadmapBoard]
    /// The dependency order over every board.
    public let order: RoadmapDependencyOrder
    /// Each warning's text, without the list bullet.
    public let warnings: [String]
    /// Each notice's text, without the list bullet: a live board due a rotation. Never fails the run.
    public let notices: [String]

    /// Whether any warning names an open item's missing or unknown tag.
    public var hasTagWarnings: Bool {
        active.contains { board in board.openItems.contains { $0.state == nil } }
    }

    /// Build the report from each folder's files, keyed by file name; names that do not end in `.md`,
    /// and `*.log.md` changelogs, are ignored. `archiveFolders` maps each `archive/<board>/` folder's
    /// name to its files.
    public init(activeFiles: [String: String],
                shippedFiles: [String: String],
                archiveFolders: [String: [String: String]] = [:]) {
        let live = Self.boards(activeFiles, shipped: false)
        notices = live.compactMap { board in
            Self.notice(board: board, text: activeFiles[board.slug + ".md"] ?? "")
        }
        active = live.map { board in
            guard let folder = archiveFolders[board.slug] else {
                return board
            }
            return RoadmapBoard(slug: board.slug,
                                feature: board.feature,
                                branch: board.branch,
                                dependsOn: board.dependsOn,
                                shipped: false,
                                done: board.done + RoadmapArchiveFolder.doneCount(files: folder),
                                openItems: board.openItems)
        }
        let flat = Self.boards(shippedFiles, shipped: true)
        let taken = Set(live.map(\.slug) + flat.map(\.slug))
        let finished = archiveFolders.keys
            .filter { !taken.contains($0) }
            .compactMap { RoadmapArchiveFolder.board(slug: $0, files: archiveFolders[$0] ?? [:]) }
        shipped = (flat + finished).sorted { RoadmapDependencyOrder.precedes($0.slug, $1.slug) }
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
            let id = RoadmapBranchId.find(inBranch: board.branch) ?? "<id>"
            let rotate = "armador roadmap rotate \(board.slug) \(id)"
            warnings.append("\(board.slug): no pending tasks left but not archived — rotate it: \(rotate)")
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
