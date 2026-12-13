//
//  RoadmapInboundLinksTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap inbound links")
struct RoadmapInboundLinksTests {
    /// What a finished rotation of `sc` under TASK-0048 removes, from the repo root.
    private static let targets = RoadmapRotation.removedFileTargets(board: "sc",
                                                                    id: "TASK-0048",
                                                                    hasLog: true,
                                                                    folder: "documentation/roadmap")

    /// `board` and `log` rotated as `sc` under FIX-0001 with no README or chunk yet.
    private static func rotate(board: String, log: String) throws -> RoadmapRotation {
        try RoadmapRotation(board: "sc",
                            id: "FIX-0001",
                            date: "2026-10-24",
                            boardText: board,
                            logText: log,
                            readmeText: nil,
                            existingChunk: nil)
    }

    @Test("links to the removed board and log are re-pointed relative to each linking file, prose untouched")
    func repointsFromEveryFolder() {
        // Given: three files in different folders, each linking the board or the log.
        let files: [(path: String, text: String)] = [
            (path: "documentation/roadmap/archive/stm.md", text: "Moved to [the board](../sc.md), see it.\n"),
            (path: "documentation/specs/a.md", text: "Intro.\n\nThe [log](../roadmap/sc.log.md \"title\") says so.\n"),
            (path: "AGENTS.md", text: "[pending](documentation/roadmap/sc.md#pending)\n")
        ]

        // When: the links are re-pointed.
        let result = RoadmapInboundLinks.rewrite(files, targets: Self.targets)

        // Then: each target reaches the chunk from its own folder; the log link lands on the chunk's
        // log heading; a fragment on the board link is kept; text, title and prose are as written.
        #expect(result.map(\.text) == [
            "Moved to [the board](sc/TASK-0048.md), see it.\n",
            "Intro.\n\nThe [log](../roadmap/archive/sc/TASK-0048.md#log \"title\") says so.\n",
            "[pending](documentation/roadmap/archive/sc/TASK-0048.md#pending)\n"
        ])
        let lines = result.flatMap(\.rewrites).map(\.summaryLine)
        #expect(lines == [
            "  relink  documentation/roadmap/archive/stm.md:1: ../sc.md → sc/TASK-0048.md",
            "  relink  documentation/specs/a.md:3: ../roadmap/sc.log.md → ../roadmap/archive/sc/TASK-0048.md#log",
            "  relink  AGENTS.md:1: documentation/roadmap/sc.md#pending → documentation/roadmap/archive/sc/TASK-0048.md#pending"
        ])
    }

    @Test("a fragment on a log link is kept, because the log's dated sections move verbatim into the chunk")
    func logFragmentKept() throws {
        // Given: a link to one dated section of the log.
        let files = [(path: "documentation/roadmap/other.md", text: "[then](sc.log.md#2026-10-22--task-00481)")]

        // When: it is re-pointed.
        let result = try #require(RoadmapInboundLinks.rewrite(files, targets: Self.targets).first)

        // Then: the section's anchor survives instead of the log heading's.
        #expect(result.text == "[then](archive/sc/TASK-0048.md#2026-10-22--task-00481)")
    }

    @Test("URLs, other files, code spans and fenced blocks are left as written, and an untouched file is not returned")
    func leavesTheRestAlone() {
        // Given: a file whose only mentions of the board are not relative links to it.
        let text = """
        [web](https://example.com/sc.md) [other](sc-two.md) `[code](sc.md)` [anchor](#sc)

        ```
        [fenced](sc.md)
        ```

        """
        let files = [(path: "documentation/roadmap/notes.md", text: text)]

        // When: the links are re-pointed.
        let result = RoadmapInboundLinks.rewrite(files, targets: Self.targets)

        // Then: nothing changes, so the file is not in the result.
        #expect(result.isEmpty)
    }

    @Test("a link from the chunk to itself keeps only its anchor")
    func selfLinkKeepsAnchor() throws {
        // Given: the chunk linking the live files it replaces.
        let files = [(path: "documentation/roadmap/archive/sc/TASK-0048.md",
                      text: "[log](../../sc.log.md) · [board](../../sc.md) · [open](../../sc.md#pending)")]

        // When: the links are re-pointed.
        let result = try #require(RoadmapInboundLinks.rewrite(files, targets: Self.targets).first)

        // Then: the log link is the chunk's log heading, the bare board link the chunk's own name.
        #expect(result.text == "[log](#log) · [board](TASK-0048.md) · [open](#pending)")
    }

    @Test("no targets means nothing is rewritten")
    func noTargets() {
        // Given/When: a file linking the board, re-pointed with no removed file.
        let result = RoadmapInboundLinks.rewrite([(path: "AGENTS.md", text: "[b](documentation/roadmap/sc.md)")],
                                                 targets: [:])

        // Then: nothing is returned.
        #expect(result.isEmpty)
    }

    @Test("the scanned files are the tracked documentation Markdown, AGENTS.md and the roadmap folder, minus the excluded")
    func scannedPaths() {
        // Given: tracked paths inside and outside documentation/, a roadmap folder outside it, and exclusions.
        let tracked = ["AGENTS.md", "README.md", "documentation/a.md", "documentation/roadmap/sc.md", "Projects/x/y.md"]
        let roadmap = ["tmp/roadmap/sc.md", "tmp/roadmap/archive/old.md", "./documentation/a.md"]

        // When: the list is built.
        let paths = RoadmapInboundLinks.scannedPaths(tracked: tracked,
                                                     roadmapFiles: roadmap,
                                                     excluding: ["documentation/roadmap/sc.md", "tmp/roadmap/sc.md"])

        // Then: unique, sorted, normalized, with README.md and Projects/ left out.
        #expect(paths == ["AGENTS.md", "documentation/a.md", "tmp/roadmap/archive/old.md"])
    }

    @Test("the removed files map to the chunk and its log heading; without a log only the board is mapped")
    func removedFileTargets() {
        // Given/When: the targets with and without a log, from the roadmap folder itself.
        let withLog = RoadmapRotation.removedFileTargets(board: "sc", id: "FIX-0001", hasLog: true, folder: "")
        let withoutLog = RoadmapRotation.removedFileTargets(board: "sc", id: "FIX-0001", hasLog: false, folder: "")

        // Then: paths are relative to the folder given.
        #expect(withLog == ["sc.md": "archive/sc/FIX-0001.md", "sc.log.md": "archive/sc/FIX-0001.md#log"])
        #expect(withoutLog == ["sc.md": "archive/sc/FIX-0001.md"])
    }

    @Test("a finished rotation re-points the moved text's links to the live files into the chunk; an unfinished one keeps them")
    func rotationSelfLinks() throws {
        // Given: a board linking its own log, once with every item done and once with one still open.
        let finishedBoard = "# SC\n\nPlan: [log](sc.log.md).\n\n- [x] **Done.** See [board](sc.md#pending).\n"
        let openBoard = finishedBoard + "- [ ] `ready` **Open.**\n"
        let log = "# SC — log\n\n## 2026-10-24 — FIX-0001: x\n\nSee [board](sc.md).\n"

        // When: both are rotated.
        let finished = try Self.rotate(board: finishedBoard, log: log)
        let open = try Self.rotate(board: openBoard, log: log)

        // Then: the finished chunk's links resolve inside it, and the summary lists each; the
        // unfinished chunk still points at the live files, which stay.
        #expect(finished.chunkText.contains("Plan: [log](#log)."))
        #expect(finished.chunkText.contains("See [board](#pending)."))
        #expect(finished.chunkText.contains("See [board](FIX-0001.md)."))
        #expect(finished.relinks.count == 3)
        #expect(finished.summaryLines(dryRun: true).contains("  relink  archive/sc/FIX-0001.md:11: ../../sc.log.md → #log"))
        #expect(open.relinks.isEmpty)
        #expect(open.removedFileTargets(folder: "documentation/roadmap").isEmpty)
        #expect(open.chunkText.contains("See [board](../../sc.md#pending)."))
    }
}
