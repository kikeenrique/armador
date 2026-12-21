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

@Suite("Roadmap archive folders")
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

    @Test("a long live board holding done items is neither a warning nor a rotation notice")
    func longBoardWithDoneItemsIsQuiet() {
        // Given: a live board of several hundred lines, with open items and done items, on a branch
        // with an id; the shared rules set no size for a board and rotate it only when its work is
        // ready to merge.
        let open = String(repeating: "- [ ] `ready` x\n", count: 300)
        let done = String(repeating: "- [x] y\n", count: 20)
        let long = "---\nfeature: Long\nbranch: fix/FIX-0049-thing\n---\n" + open + done
        let report = RoadmapReport(activeFiles: ["long.md": long], shippedFiles: [:])

        // When: both views are rendered.
        let lines = report.boardLines + report.openLines

        // Then: no warning, and no line mentions a notice, a budget or a rotation.
        #expect(report.warnings.isEmpty)
        #expect(!lines.contains { $0.contains("NOTICES") || $0.hasPrefix("ℹ") })
        #expect(!lines.contains { $0.contains("budget") || $0.contains("rotate") })
    }

    @Test("an untagged open item still warns on a board that holds a done item, and the view ends there")
    func warningsEndTheView() throws {
        // Given: an untagged open item on a board that also holds a done item.
        let report = RoadmapReport(activeFiles: ["net.md": Self.board("Net", body: "- [ ] **No tag**\n- [x] y")],
                                   shippedFiles: [:])

        // When: the board view is rendered.
        let lines = report.boardLines

        // Then: the warning fires, and its block is the last thing the view prints.
        let warnings = try #require(lines.firstIndex(of: "⚠  WARNINGS"))
        #expect(report.warnings == ["net:5: open item has no state tag — No tag"])
        #expect(Array(lines.suffix(from: warnings)) == Array(report.warningLines.dropFirst()))
        #expect(!lines.contains { $0.contains("NOTICES") })
    }
}
