//
//  RoadmapRotationContinuationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap rotation of a reopened board")
struct RoadmapRotationContinuationTests {
    private static let frontmatter = "---\nfeature: SC\nbranch: task/TASK-0048-x\ndepends_on: []\n---\n"

    private static func rotate(board: String,
                               log: String?,
                               date: String,
                               readme: String?,
                               existingChunk: String?) throws -> RoadmapRotation {
        try RoadmapRotation(board: "sc",
                            id: "TASK-0048",
                            date: date,
                            boardText: board,
                            logText: log,
                            readmeText: readme,
                            existingChunk: existingChunk)
    }

    /// The first close-out: two items, every one done, so the feature finished.
    private static func firstCloseOut() throws -> RoadmapRotation {
        try rotate(board: frontmatter + "\n# SC\n\n- [x] **One.**\n- [x] **Two.**\n",
                   log: "# SC — log\n\n## 2026-10-24 — TASK-0048.1: one\n\nFirst.\n",
                   date: "2026-10-24",
                   readme: nil,
                   existingChunk: nil)
    }

    @Test("a reopened board closed under the same id appends a dated continuation and keeps the earlier text")
    func continuationShape() throws {
        // Given: the first close-out's chunk and README, and the board reopened with one item, now done.
        let first = try Self.firstCloseOut()
        let reopened = Self.frontmatter + "\n# SC\n\nReopened for one gap.\n\n## Pending\n\n- [x] **Three.**\n"
        let log = "# SC — log\n\n## 2026-10-26 — TASK-0048.3: three\n\nThird.\n"

        // When: it is rotated again under TASK-0048.
        let second = try Self.rotate(board: reopened,
                                     log: log,
                                     date: "2026-10-26",
                                     readme: first.readmeText,
                                     existingChunk: first.chunkText)

        // Then: the earlier chunk is a byte-for-byte prefix, followed by the continuation's sections.
        #expect(second.continued)
        #expect(second.finished)
        #expect(second.chunkText == first.chunkText + """

        ## Continued — 2026-10-26

        Reopened under TASK-0048 and frozen again at its close-out on 2026-10-26: what the board and its log \
        held since the text above. Never edited.

        ## Done items — continued 2026-10-26

        - [x] **Three.**

        ## Board at the finish — continued 2026-10-26

        Reopened for one gap.

        ## Pending

        ## Log — continued 2026-10-26

        ## 2026-10-26 — TASK-0048.3: three

        Third.

        """)
        #expect(RoadmapArchiveFolder.doneCount(chunk: second.chunkText) == 3)
    }

    @Test("the README's line for the id is replaced, with both dates and the total, not repeated")
    func readmeLineReplaced() throws {
        // Given: the first close-out, and the reopened board with one item done and one still open.
        let first = try Self.firstCloseOut()
        let reopened = "# SC\n\n- [x] **Three.**\n- [ ] `ready` **Four.**\n"

        // When: it is rotated again under TASK-0048 while work stays open.
        let second = try Self.rotate(board: reopened,
                                     log: nil,
                                     date: "2026-10-26",
                                     readme: first.readmeText,
                                     existingChunk: first.chunkText)

        // Then: one line for the id, counting all three items, no longer finished.
        #expect(second.readmeLineReplaced)
        #expect(second.readmeLine == "- [TASK-0048](TASK-0048.md) — 2026-10-24, continued 2026-10-26 — 3 items")
        #expect(second.readmeText == """
        # SC — archive

        The frozen history of the `sc` roadmap board: one chunk per merged branch, oldest first.

        - [TASK-0048](TASK-0048.md) — 2026-10-24, continued 2026-10-26 — 3 items

        """)
        #expect(second.boardText?.contains("- [ ] `ready` **Four.**") == true)
        #expect(second.summaryLines(dryRun: true).contains(
            "  chunk   continue archive/sc/TASK-0048.md: append ## Continued — 2026-10-26; its earlier text stays"
        ))
        #expect(second.summaryLines(dryRun: true).contains { $0.hasPrefix("  index   replace TASK-0048's line in ") })
    }

    @Test("a continuation that finishes the feature puts the frontmatter on top of a chunk that had none")
    func frontmatterOnTop() throws {
        // Given: a first close-out with work still open, so its chunk has no frontmatter.
        let board = Self.frontmatter + "\n# SC\n\n- [x] **One.**\n- [ ] `ready` **Two.**\n"
        let first = try Self.rotate(board: board, log: nil, date: "2026-10-24", readme: nil, existingChunk: nil)
        let closing = try #require(first.boardText).replacingOccurrences(of: "- [ ] `ready` **Two.**", with: "- [x] **Two.**")

        // When: the rest is done and it is rotated again under the same id.
        let second = try Self.rotate(board: closing,
                                     log: nil,
                                     date: "2026-10-26",
                                     readme: first.readmeText,
                                     existingChunk: first.chunkText)

        // Then: the frontmatter opens the chunk, the earlier text follows unchanged, and the archive
        // folder reads the finished feature from it.
        #expect(second.chunkText.hasPrefix(Self.frontmatter + "\n" + first.chunkText))
        let folder = try #require(RoadmapArchiveFolder.board(slug: "sc", files: ["TASK-0048.md": second.chunkText]))
        #expect(folder.feature == "SC")
        #expect(folder.done == 2)
        #expect(second.readmeLine.hasSuffix(" — 2 items — the feature finished"))
    }

    @Test("links in the earlier text that the finishing continuation kills are re-pointed into the chunk")
    func earlierDeadLinksRepointed() throws {
        // Given: a first close-out with work open, whose moved item links the live log, which stayed.
        let board = "# SC\n\n- [x] **One.** See [log](sc.log.md).\n- [ ] `ready` **Two.**\n"
        let first = try Self.rotate(board: board, log: "# SC — log\n", date: "2026-10-24", readme: nil, existingChunk: nil)
        #expect(first.chunkText.contains("See [log](../../sc.log.md)."))
        let closing = try #require(first.boardText).replacingOccurrences(of: "- [ ] `ready` **Two.**", with: "- [x] **Two.**")

        // When: the rest is done and it is rotated again, which removes the log.
        let second = try Self.rotate(board: closing,
                                     log: first.logText,
                                     date: "2026-10-26",
                                     readme: first.readmeText,
                                     existingChunk: first.chunkText)

        // Then: the earlier link now lands on the chunk's own log heading, the only change to that text.
        #expect(second.chunkText.contains("See [log](#log)."))
        #expect(second.relinks.map(\.oldTarget) == ["../../sc.log.md"])
    }

    @Test("a chunk with no README line for the id still continues, and the README gains the line")
    func readmeWithoutLine() throws {
        // Given: the first close-out's chunk, but a README that never listed it.
        let first = try Self.firstCloseOut()
        let readme = "# SC — archive\n\nIntro.\n"

        // When: the reopened board is rotated again.
        let second = try Self.rotate(board: "# SC\n\n- [x] **Three.**\n",
                                     log: nil,
                                     date: "2026-10-26",
                                     readme: readme,
                                     existingChunk: first.chunkText)

        // Then: the line is appended, with only this close-out's date and the chunk's total.
        #expect(second.readmeLineReplaced == false)
        #expect(second.readmeText == readme + "- [TASK-0048](TASK-0048.md) — 2026-10-26 — 3 items — the feature finished\n")
    }
}
