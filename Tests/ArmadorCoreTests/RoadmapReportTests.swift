//
//  RoadmapReportTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap board parsing")
struct RoadmapBoardTests {
    @Test("frontmatter gives feature, branch and a depends_on list with brackets and quotes stripped")
    func frontmatter() {
        // Given: a board whose header names a feature, a branch and three dependencies.
        let text = """
        ---
        feature: Sync & sharing (J17 / J18)
        branch: feature/sync-sharing
        depends_on: [persistence, "bucket-b" , 'visionos']
        ---
        # Sync
        """

        // When: the board is parsed.
        let board = RoadmapBoard.parse(slug: "sync-sharing", text: text, shipped: false)

        // Then: every field is read and each dependency is a bare slug.
        #expect(board.feature == "Sync & sharing (J17 / J18)")
        #expect(board.branch == "feature/sync-sharing")
        #expect(board.dependsOn == ["persistence", "bucket-b", "visionos"])
    }

    @Test("a board without frontmatter is named by its slug and depends on nothing")
    func noFrontmatter() {
        // Given/When: a board that opens straight with its body.
        let board = RoadmapBoard.parse(slug: "app-icon", text: "# Icon\n- [x] done\n", shipped: true)

        // Then: the slug stands in for the feature, and the done item is still counted.
        #expect(board.feature == "app-icon")
        #expect(board.branch.isEmpty)
        #expect(board.dependsOn.isEmpty)
        #expect(board.done == 1)
    }

    @Test("checkboxes are counted at any indentation, nested sub-items included, [X] as done")
    func counting() {
        // Given: open and done items at three indentation levels, one done item with a capital X, and
        // lines that only look like checkboxes.
        let text = """
        ---
        feature: F
        ---
        - [ ] `ready` **A**
          - [ ] `owner` **A.1**
            - [x] **A.1.a**
        - [X] **B**
        -[ ] `ci` tight spacing still counts
        - [] not a checkbox
        text - [ ] mid-line is not one
        """

        // When: the board is parsed.
        let board = RoadmapBoard.parse(slug: "f", text: text, shipped: false)

        // Then: three open, two done — and the open ones carry their 1-based file line numbers.
        #expect(board.pending == 3)
        #expect(board.done == 2)
        #expect(board.openItems.map(\.line) == [4, 5, 8])
    }

    @Test("status is derived: archive is shipped, open+done in progress, only open planned, only done flagged",
          arguments: [
              (true, "- [ ] `ready` x\n- [x] y", RoadmapBoardStatus.shipped),
              (false, "- [ ] `ready` x\n- [x] y", .inProgress),
              (false, "- [ ] `ready` x", .planned),
              (false, "- [x] y", .doneUnarchived),
              (false, "no items", .doneUnarchived)
          ])
    func status(shipped: Bool, body: String, expected: RoadmapBoardStatus) {
        // Given/When: a board with the given items in the given folder.
        let board = RoadmapBoard.parse(slug: "f", text: body, shipped: shipped)

        // Then: the status follows the folder first, then the counts.
        #expect(board.status == expected)
    }

    @Test("each state tag after the checkbox is read as that state", arguments: RoadmapItemState.allCases)
    func tagParsing(state: RoadmapItemState) throws {
        // Given: an open item tagged with the state.
        let text = "- [ ] `\(state.rawValue)` **Headline**"

        // When: the board is parsed.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: text, shipped: false).openItems.first)

        // Then: the tag is the state, and the headline excludes it.
        #expect(item.state == state)
        #expect(item.headline == "Headline")
    }

    @Test("a done item needs no tag, and a tag on one is ignored")
    func doneItemsIgnoreTags() {
        // Given: two done items, one tagged with a valid state and one with a nonsense tag.
        let text = "- [x] `ready` **A**\n- [x] `bogus` **B**\n- [x] **C**"

        // When: the board is parsed.
        let board = RoadmapBoard.parse(slug: "f", text: text, shipped: false)

        // Then: they count as done and none becomes an open item.
        #expect(board.done == 3)
        #expect(board.openItems.isEmpty)
    }
}

@Suite("Roadmap headlines")
struct RoadmapHeadlineTests {
    @Test("a bold span closed at the line end and reopened on the next line is one headline")
    func wrappedBold() throws {
        // Given: the boards' wrap shape — bold closed at the end of line 1, reopened on line 2,
        // followed by plain text.
        let text = """
        - [ ] `owner` **Postal-code province: show the foral outcome? — an OWNER**
          **decision, filed today.** (1) A foral territory now yields `.notCovered`.
        """

        // When: the board is parsed.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: text, shipped: false).openItems.first)

        // Then: both bold halves join with one space, and the plain text after them is left out.
        #expect(item.headline == "Postal-code province: show the foral outcome? — an OWNER decision, filed today.")
    }

    @Test("a bold span left open at the line end continues onto the next line")
    func openBold() throws {
        // Given: a bold span that spans two lines without closing on the first.
        let text = "- [ ] `ready` **B6 — Photos per\n  item** and more"

        // When: the board is parsed.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: text, shipped: false).openItems.first)

        // Then: the headline is the whole span.
        #expect(item.headline == "B6 — Photos per item")
    }

    @Test("markdown is stripped: code spans, emphasis and links down to their text")
    func markdownStripped() throws {
        // Given: a headline with a code span, a link and italic text.
        let text = "- [ ] `ready` **Wire `SampleDownloadKit` per [the spec](specs/x.md) *now***"

        // When: the board is parsed.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: text, shipped: false).openItems.first)

        // Then: only the words remain.
        #expect(item.headline == "Wire SampleDownloadKit per the spec now")
    }

    @Test("an asterisk inside a code span is kept; only the span's backticks and the emphasis go")
    func asteriskInCodeSpan() throws {
        // Given: a bold headline holding a glob in a code span and an italic word after it.
        let text = "- [ ] `ready` **Port the `scripts/*.swift` wrappers *first***"

        // When: the board is parsed.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: text, shipped: false).openItems.first)

        // Then: the glob keeps its `*`; the backticks and the italic markers are gone.
        #expect(item.headline == "Port the scripts/*.swift wrappers first")
    }

    @Test("an item with no leading bold span falls back to its first line's text")
    func fallback() throws {
        // Given: a plain item that wraps onto a second line.
        let text = "- [ ] `kept` Synced-photo blobs — `CKAsset` strategy\n  when photos sync"

        // When: the board is parsed.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: text, shipped: false).openItems.first)

        // Then: only the first line counts, stripped.
        #expect(item.headline == "Synced-photo blobs — CKAsset strategy")
    }

    @Test("truncation keeps the width and ends in an ellipsis; a short text is untouched")
    func truncation() {
        // Given/When/Then: a long text is cut to the width with … as its last character.
        let cut = RoadmapHeadline.truncate(String(repeating: "a", count: 200), to: 10)
        #expect(cut == "aaaaaaaaa…")
        #expect(cut.count == 10)
        #expect(RoadmapHeadline.truncate("short", to: 10) == "short")
    }
}

@Suite("Roadmap report")
struct RoadmapReportTests {
    private static func board(_ feature: String, depends: String = "", body: String) -> String {
        "---\nfeature: \(feature)\ndepends_on: [\(depends)]\n---\n\(body)\n"
    }

    @Test("dependency order puts dependencies first, ties in code-point order")
    func dependencyOrder() {
        // Given: c depends on a, b depends on c, and a stands alone.
        let report = RoadmapReport(activeFiles: [
            "a.md": Self.board("A", body: "- [ ] `ready` x"),
            "b.md": Self.board("B", depends: "c", body: "- [ ] `ready` x"),
            "c.md": Self.board("C", depends: "a", body: "- [ ] `ready` x")
        ], shippedFiles: [:])

        // When/Then: a, then c, then b — and no warning.
        #expect(report.order.slugs == ["a", "c", "b"])
        #expect(report.warnings.isEmpty)
    }

    @Test("a dependency cycle is a warning, and its members still appear at the end of the order")
    func cycle() {
        // Given: x and y depend on each other; z depends on nothing.
        let report = RoadmapReport(activeFiles: [
            "x.md": Self.board("X", depends: "y", body: "- [ ] `ready` x"),
            "y.md": Self.board("Y", depends: "x", body: "- [ ] `ready` x"),
            "z.md": Self.board("Z", body: "- [ ] `ready` x")
        ], shippedFiles: [:])

        // When/Then: z is placed, the cycle follows sorted, and the warning names both.
        #expect(report.order.slugs == ["z", "x", "y"])
        #expect(report.warnings == ["dependency cycle among: x, y"])
    }

    @Test("an unknown depends_on is a warning; a board with nothing open is a note that names the rotation")
    func structuralWarnings() {
        // Given: one board depending on a slug that does not exist, one with only done items.
        let report = RoadmapReport(activeFiles: [
            "a.md": Self.board("A", depends: "ghost", body: "- [ ] `ready` x"),
            "b.md": Self.board("B", body: "- [x] y"),
            "b.log.md": "- [ ] a changelog is never read"
        ], shippedFiles: [:])

        // When/Then: only the first can fail the command, both views print the note above the warnings, and
        // the changelog contributed nothing.
        #expect(report.warnings == ["a: depends_on unknown feature 'ghost'"])
        #expect(report.notes == [
            "b: nothing is open — rotate it once its work has no task open on any board: armador roadmap rotate b <id>"
        ])
        #expect(report.noteLines == ["", "ℹ  NOTES", "  - \(report.notes[0])"])
        for lines in [report.boardLines, report.openLines] {
            #expect(Array(lines.suffix(6)) == report.noteLines + report.warningLines)
        }
        #expect(report.active.map(\.slug) == ["a", "b"])
    }

    @Test("an untagged or unknown-tagged open item is a warning naming slug, line and headline")
    func tagWarnings() {
        // Given: a board with a valid, a missing and an unknown tag; an archived board with an
        // untagged open item, which is history and is not checked.
        let report = RoadmapReport(activeFiles: [
            "net.md": Self.board("Net", body: "- [ ] `ready` **Fine**\n- [ ] **No tag here**\n- [ ] `soon` **Odd tag**")
        ], shippedFiles: [
            "old.md": Self.board("Old", body: "- [ ] **frozen**\n- [x] y")
        ])

        // When/Then: two warnings, each with the 1-based file line, and the tag-set hint is printed.
        #expect(report.warnings == [
            "net:6: open item has no state tag — No tag here",
            "net:7: unknown state tag `soon` — Odd tag"
        ])
        #expect(report.warningLines
            .last?
            .hasPrefix("  state tags: ready · ci · device · owner · external · blocked · kept") == true)
    }

    @Test("the board row keeps the original columns and appends non-zero state counts in display order")
    func rowCounts() {
        // Given: an active board with owner ×2, ready ×1, ci ×1 and one untagged item, plus a shipped board.
        let body = "- [ ] `owner` a\n- [ ] `ci` b\n- [ ] `owner` c\n- [ ] `ready` d\n- [ ] e\n- [x] f"
        let report = RoadmapReport(activeFiles: ["net.md": Self.board("Networking", body: body)],
                                   shippedFiles: ["old.md": Self.board("Old", body: "- [x] y")])

        // When: the board view is rendered.
        let lines = report.boardLines

        // Then: the active row ends with the counts in display order; the shipped row has none.
        let active = "  Networking" + String(repeating: " ", count: 34) + "  1✓  5▫   (net)   ready 1 · ci 1 · owner 2"
        #expect(lines.contains(active))
        #expect(lines.contains("  Old" + String(repeating: " ", count: 41) + "  1✓  0▫   (old)"))
    }

    @Test("the board view's layout matches the established format line for line")
    func boardLayout() {
        // Given: a planned board depending on a shipped one, all tags valid.
        let report = RoadmapReport(activeFiles: ["sync.md": Self.board("Sync", depends: "persistence", body: "- [ ] `owner` a")],
                                   shippedFiles: ["persistence.md": Self.board("Persistence", body: "- [x] y")])

        // When/Then: header, groups, dependency order — no warnings block.
        #expect(report.boardLines == [
            "ROADMAP  —  documentation/roadmap/  (generated; edit the files, not this)",
            String(repeating: "=", count: 72),
            "",
            "▫  Planned",
            "  Sync" + String(repeating: " ", count: 40) + "  0✓  1▫   (sync)   owner 1",
            "",
            "✓  Shipped (archive/)",
            "  Persistence" + String(repeating: " ", count: 33) + "  1✓  0▫   (persistence)",
            "",
            "Dependency order",
            "  1. ✓ Persistence",
            "  2. ▫ Sync  ← needs persistence"
        ])
    }

    @Test("--open groups items by state in display order, untagged last, with a total")
    func openGrouping() {
        // Given: two boards whose items are tagged out of display order, plus one untagged item.
        let report = RoadmapReport(activeFiles: [
            "aa.md": Self.board("AA", body: "- [ ] `kept` **K**\n- [ ] `ready` **R1**\n- [ ] **U**"),
            "b.md": Self.board("B", body: "- [ ] `ready` **R2**\n- [ ] `ci` **C**\n- [x] **done**")
        ], shippedFiles: [:])

        // When: the open view is rendered.
        let lines = report.openLines

        // Then: groups follow ready, ci, …, kept, untagged; slugs are padded to one column.
        let body = Array(lines.prefix { $0 != "⚠  WARNINGS" }.dropFirst(2))
        #expect(body == [
            "",
            "ready — can be done now  (2)",
            "  aa  R1",
            "  b   R2",
            "",
            "ci — done locally, closes when a CI run confirms it  (1)",
            "  b   C",
            "",
            "kept — the owner keeps it open on purpose  (1)",
            "  aa  K",
            "",
            "untagged — no valid state tag (see the warnings)  (1)",
            "  aa  U",
            "",
            "5 open items on 2 active boards",
            ""
        ])
    }

    @Test("--open truncates a long headline so the line stays within 130 columns")
    func openTruncation() throws {
        // Given: an item whose headline alone is longer than a line.
        let long = String(repeating: "word ", count: 60).trimmingCharacters(in: .whitespaces)
        let report = RoadmapReport(activeFiles: ["slug.md": Self.board("S", body: "- [ ] `ready` **\(long)**")],
                                   shippedFiles: [:])

        // When: the open view is rendered.
        let line = try #require(report.openLines.first { $0.hasPrefix("  slug  ") })

        // Then: exactly the width, ending in an ellipsis.
        #expect(line.count == RoadmapHeadline.lineWidth)
        #expect(line.hasSuffix("…"))
    }
}
