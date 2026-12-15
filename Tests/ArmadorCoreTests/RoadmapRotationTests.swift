//
//  RoadmapRotationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap rotation")
struct RoadmapRotationTests {
    private static let board = """
    ---
    feature: Source comments
    branch: task/TASK-0048-source-comment-cleanup
    depends_on: []
    ---

    # Source comments

    Intro paragraph.

    ## Pending

    - [x] **A — done.**
      Continuation of A.
      - [x] **A.1 — nested done.**
    - [ ] `owner` **B — open.**
      Continuation of B.
      - [x] **B.1 — done under an open parent.**
    - [x] **C — done, two paragraphs.**

      Second paragraph of C.
    - [ ] `blocked` **D — open.**
    - [x] **E — done, but holds open work.**
      - [ ] `ready` **E.1 — open.**

    ```
    - [x] a fenced example is not an item
    ```

    """

    private static let log = """
    # Source comments — log

    Narrative for the board.

    ## 2026-10-22 — TASK-0048.1: first

    Text one.

    ## 2026-10-23 — TASK-0048.2: second

    Text two.

    """

    private static func rotate(board: String = Self.board,
                               id: String = "TASK-0048",
                               log: String? = Self.log,
                               readme: String? = nil,
                               existingChunk: String? = nil) throws -> RoadmapRotation {
        try RoadmapRotation(board: "source-comments",
                            id: id,
                            date: "2026-10-24",
                            boardText: board,
                            logText: log,
                            readmeText: readme,
                            existingChunk: existingChunk)
    }

    @Test("done items move with their continuation lines; open items and their text stay in order")
    func doneItemsMove() throws {
        // Given/When: the mixed board is rotated.
        let rotation = try Self.rotate()
        let board = try #require(rotation.boardText)

        // Then: A (with A.1), B.1 and C moved; E stays because it holds an open item; the fenced
        // example stays; B, D and E.1 are untouched and in order.
        #expect(rotation.itemsMoved == 3)
        #expect(rotation.openItemsLeft == 3)
        #expect(!board.contains("A — done"))
        #expect(!board.contains("B.1"))
        #expect(!board.contains("Second paragraph of C"))
        #expect(board.contains("""
        - [ ] `owner` **B — open.**
          Continuation of B.
        - [ ] `blocked` **D — open.**
        - [x] **E — done, but holds open work.**
          - [ ] `ready` **E.1 — open.**
        """))
        #expect(board.contains("- [x] a fenced example is not an item"))
        #expect(board.hasSuffix("```\n"))
    }

    @Test("the chunk holds the moved items, dedented, then the log narrative, under a title naming feature and id")
    func chunkLayout() throws {
        // Given/When: the mixed board is rotated.
        let chunk = try Self.rotate().chunkText

        // Then: no frontmatter (the feature continues), the title, items in file order, the log verbatim.
        #expect(chunk.hasPrefix("# Source comments — TASK-0048\n"))
        #expect(chunk.contains("""
        ## Done items

        - [x] **A — done.**
          Continuation of A.
          - [x] **A.1 — nested done.**
        - [x] **B.1 — done under an open parent.**
        - [x] **C — done, two paragraphs.**

          Second paragraph of C.

        ## Log

        ## 2026-10-22 — TASK-0048.1: first
        """))
        #expect(chunk.hasSuffix("Text two.\n"))
        #expect(RoadmapArchiveFolder.doneCount(chunk: chunk) == 4)
    }

    @Test("the log keeps its title and preamble and loses its whole body")
    func logBodyMoves() throws {
        // Given/When: the mixed board is rotated.
        let rotation = try Self.rotate()

        // Then: the preamble stays, ending in one newline, and both sections are counted.
        #expect(rotation.logText == "# Source comments — log\n\nNarrative for the board.\n")
        #expect(rotation.logSectionsMoved == 2)
        #expect(rotation.logLinesMoved == 7)
    }

    @Test("the archive link is inserted once under the title, and a second rotation does not repeat it")
    func linkInsertedOnce() throws {
        // Given: a first rotation, then a board that gains a new done item, rotated under another id.
        let first = try Self.rotate()
        let afterFirst = try #require(first.boardText)
        let next = afterFirst.replacingOccurrences(of: "- [ ] `blocked` **D — open.**", with: "- [x] **D — now done.**")
        let second = try Self.rotate(board: next, id: "TASK-0049", log: first.logText, readme: first.readmeText)
        let board = try #require(second.boardText)

        // Then: the link sits right under the title after the first, and appears once after the second.
        let link = RoadmapRotation.archiveLink(board: "source-comments")
        #expect(first.linkInserted)
        #expect(afterFirst.contains("# Source comments\n\n\(link)\n\nIntro paragraph."))
        #expect(!second.linkInserted)
        #expect(board.components(separatedBy: link).count == 2)
        #expect(second.itemsMoved == 1)
        #expect(second.logLinesMoved == 0)
    }

    @Test("the README is created with a title and one line, then gains one line per rotation")
    func readmeLines() throws {
        // Given/When: two rotations, the second reading the first's README.
        let first = try Self.rotate()
        let board = try #require(first.boardText).replacingOccurrences(of: "- [ ] `blocked` **D — open.**",
                                                                       with: "- [x] **D — now done.**")
        let second = try Self.rotate(board: board, id: "FIX-0050", log: nil, readme: first.readmeText)

        // Then: the line format is `- [<id>](<id>.md) — <date> — <n> item(s)`, appended in order.
        #expect(first.readmeCreated)
        #expect(first.readmeText == """
        # Source comments — archive

        The frozen history of the `source-comments` roadmap board: one chunk per merged branch, oldest first.

        - [TASK-0048](TASK-0048.md) — 2026-10-24 — 3 items

        """)
        #expect(!second.readmeCreated)
        #expect(second.readmeText.hasSuffix("""
        - [TASK-0048](TASK-0048.md) — 2026-10-24 — 3 items
        - [FIX-0050](FIX-0050.md) — 2026-10-24 — 1 item

        """))
        #expect(second.chunkPath == "archive/source-comments/FIX-0050.md")
    }

    @Test("a file at the chunk's path that is not a rotation chunk for the id is refused",
          arguments: [
              "# Notes\n\nHand-written.\n",
              "# Source comments — TASK-0049\n\n## Done items\n\nNone.\n\n## Log\n\nNone.\n",
              "# Source comments — TASK-0048\n\nNo sections.\n"
          ])
    func refusesForeignChunk(existing: String) {
        // Given/When/Then: the file is not titled for TASK-0048 or lacks a rotation's sections, so nothing is planned.
        #expect(throws: RoadmapRotationError.chunkExists("archive/source-comments/TASK-0048.md")) {
            try Self.rotate(existingChunk: existing)
        }
    }

    @Test("a board with no done item and a log with no narrative is refused")
    func refusesNothingToMove() {
        // Given: only open items, and a log that is all preamble.
        let board = "# B\n\n- [ ] `ready` **Open.**\n"

        // When/Then: there is nothing to rotate.
        #expect(throws: RoadmapRotationError.nothingToMove("source-comments")) {
            try Self.rotate(board: board, log: "# B — log\n\nPreamble only.\n")
        }
    }

    @Test("ids are FEAT, FIX, TASK or ADR plus four digits",
          arguments: [
              ("TASK-0048", true), ("FEAT-0046", true), ("FIX-0049", true), ("ADR-0031", true),
              ("TASK-0048.4", false), ("TASK-48", false), ("task-0048", false), ("BUG-0001", false), ("TASK0048", false)
          ])
    func idValidation(id: String, valid: Bool) {
        // Given/When/Then: the shape alone decides.
        #expect(RoadmapBranchId.isValid(id) == valid)
    }

    @Test("an invalid id is refused before anything is read")
    func refusesInvalidId() {
        // Given/When/Then: a dotted task counter is not a work id, and the message says so.
        #expect(throws: RoadmapRotationError.invalidId("TASK-0048.4")) {
            try Self.rotate(id: "TASK-0048.4")
        }
        let message = RoadmapRotationError.invalidId("TASK-0048.4").message
        #expect(message.hasPrefix("roadmap rotate: 'TASK-0048.4' is not a work id"))
        #expect(message.contains("with no dotted task counter"))
    }

    @Test("a branch name yields its id; one off the scheme yields none")
    func idFromBranch() {
        // Given/When/Then: the id is the kind and number after the last slash.
        #expect(RoadmapBranchId.find(inBranch: "task/TASK-0048-source-comment-cleanup") == "TASK-0048")
        #expect(RoadmapBranchId.find(inBranch: "feature/visionos") == nil)
    }

    @Test("with no open item left the feature is finished: board and log go, the chunk keeps frontmatter and board text")
    func finishedFeature() throws {
        // Given: a board whose items are all done.
        let board = """
        ---
        feature: Persistence
        depends_on: [collections]
        ---

        # Persistence

        Context that only the board held.

        ## Done

        - [x] **One.**
        - [x] **Two.**

        """

        // When: it is rotated.
        let rotation = try Self.rotate(board: board)

        // Then: the live files are removed, and the chunk opens with the frontmatter and keeps the context.
        #expect(rotation.finished)
        #expect(rotation.boardText == nil)
        #expect(rotation.logText == nil)
        #expect(rotation.chunkText
            .hasPrefix("---\nfeature: Persistence\ndepends_on: [collections]\n---\n\n# Persistence — TASK-0048\n"))
        #expect(rotation.chunkText.contains("## Board at the finish\n\nContext that only the board held.\n\n## Done\n\n## Log"))
        #expect(rotation.readmeLine == "- [TASK-0048](TASK-0048.md) — 2026-10-24 — 2 items — the feature finished")
        #expect(rotation.summaryLines(dryRun: true)
            .contains { $0.hasPrefix("  remove  source-comments.md and source-comments.log.md") })
    }

    @Test("the dry-run summary names every file the rotation touches")
    func summary() throws {
        // Given/When: the mixed board's plan, printed as a dry run.
        let lines = try Self.rotate().summaryLines(dryRun: true)

        // Then: one line per file, in a fixed order.
        #expect(lines == [
            "roadmap rotate source-comments TASK-0048  (dry run — nothing written)",
            "  board   source-comments.md: 3 done items move out; 3 open items stay",
            "  log     source-comments.log.md: 2 sections (7 lines) move out; its title stays",
            "  chunk   write archive/source-comments/TASK-0048.md",
            "  index   create archive/source-comments/README.md: - [TASK-0048](TASK-0048.md) — 2026-10-24 — 3 items",
            "  link    add under source-comments.md's title: " + RoadmapRotation.archiveLink(board: "source-comments")
        ])
    }

    @Test("the rotation date is UTC YYYY-MM-DD")
    func utcDate() {
        // Given/When/Then: a quarter to midnight UTC is still that day.
        #expect(RoadmapRotation.utcDate(Date(timeIntervalSince1970: 1_761_349_500)) == "2025-10-24")
    }
}
