//
//  RoadmapArchiveFolderTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap archive folders and notices")
struct RoadmapArchiveFolderTests {
    private static func board(_ feature: String, depends: String = "", body: String) -> String {
        "---\nfeature: \(feature)\ndepends_on: [\(depends)]\n---\n\(body)\n"
    }

    @Test("a depends_on naming a feature finished into archive/<board>/ resolves, as a flat archive does")
    func folderResolves() throws {
        // Given: a finished feature rotated into its folder, a flat-archived one, and an active board
        // depending on both.
        let finished = try RoadmapRotation(
            board: "persistence",
            id: "FEAT-0010",
            date: "2026-10-24",
            boardText: Self.board("Persistence", body: "# P\n\n- [x] **One.**\n- [x] **Two.**"),
            logText: nil,
            readmeText: nil,
            existingChunk: nil
        )
        let report = RoadmapReport(
            activeFiles: ["sync.md": Self.board("Sync", depends: "persistence, icons", body: "- [ ] `owner` x")],
            shippedFiles: ["icons.md": Self.board("Icons", body: "- [x] y")],
            archiveFolders: ["persistence": [
                "FEAT-0010.md": finished.chunkText,
                "README.md": finished.readmeText
            ]]
        )

        // When/Then: no unknown-feature warning; the folder is a shipped board named by its frontmatter.
        #expect(report.warnings.isEmpty)
        let persistence = try #require(report.board("persistence"))
        #expect(persistence.shipped)
        #expect(persistence.feature == "Persistence")
        #expect(persistence.done == 2)
        #expect(report.shipped.map(\.slug) == ["icons", "persistence"])
        #expect(report.order.slugs == ["icons", "persistence", "sync"])
    }

    @Test("an active board with an archive folder counts its archived done items and stays active")
    func activeFolderAddsDone() throws {
        // Given: a live board with one open item and a folder holding one archived done item.
        let chunk = "# S — TASK-0048\n\n## Done items\n\n- [x] **Old.**\n\n## Log\n\n- [x] not an item\n"
        let report = RoadmapReport(activeFiles: ["sync.md": Self.board("Sync", body: "- [ ] `owner` x")],
                                   shippedFiles: [:],
                                   archiveFolders: ["sync": ["TASK-0048.md": chunk, "README.md": "# S\n"]])

        // When/Then: one board, in progress, with the archived item counted once.
        let sync = try #require(report.board("sync"))
        #expect(!sync.shipped)
        #expect(sync.done == 1)
        #expect(sync.status == .inProgress)
        #expect(report.shipped.isEmpty)
    }

    @Test("a board over the line budget or holding a done item gets a notice that is not a warning")
    func notices() {
        // Given: one long board, one with a done item and a branch id, one within budget.
        let long = Self.board("Long", body: String(repeating: "- [ ] `ready` x\n", count: RoadmapReport.liveBoardLineBudget))
        let report = RoadmapReport(activeFiles: [
            "long.md": long,
            "done.md": "---\nfeature: Done\nbranch: fix/FIX-0049-thing\n---\n- [ ] `ready` a\n- [x] b\n",
            "fine.md": Self.board("Fine", body: "- [ ] `ready` x")
        ], shippedFiles: [:])

        // When/Then: two notices, no warning — so the command's exit code stays 0.
        #expect(report.warnings.isEmpty)
        #expect(report.notices == [
            "done: 1 done item — rotate at close-out: armador roadmap rotate done FIX-0049",
            "long: 155 lines (budget 150) — rotate at close-out: armador roadmap rotate long <id>"
        ])
        #expect(report.boardLines.suffix(3) == [
            "ℹ  NOTICES  (advice; never fails the run)",
            "  - " + report.notices[0],
            "  - " + report.notices[1]
        ])
        #expect(!report.openLines.contains { $0.hasPrefix("ℹ") })
    }

    @Test("an existing warning still fires beside a notice, and the warnings block comes first")
    func warningsThenNotices() throws {
        // Given: an untagged open item on a board that also holds a done item.
        let report = RoadmapReport(activeFiles: ["net.md": Self.board("Net", body: "- [ ] **No tag**\n- [x] y")],
                                   shippedFiles: [:])

        // When: the board view is rendered.
        let lines = report.boardLines

        // Then: the warning still fires, and the notice block follows the warnings block.
        let warnings = try #require(lines.firstIndex(of: "⚠  WARNINGS"))
        let notices = try #require(lines.firstIndex { $0.hasPrefix("ℹ  NOTICES") })
        #expect(warnings < notices)
        #expect(report.warnings == ["net:5: open item has no state tag — No tag"])
    }
}
