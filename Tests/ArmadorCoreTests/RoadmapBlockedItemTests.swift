//
//  RoadmapBlockedItemTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap blocked items")
struct RoadmapBlockedItemTests {
    private static let blocked = """
    - [ ] `blocked` **FEAT-0001.5, in a run — No tvOS picture has been recorded.** Seen: the plan
      lists the target.
      - *Waits on:* the fourth app, at a pin that
        carries `snapshot-record`.
      - *Done when:* one module is recorded there and verified.
    """

    private static func report(_ body: String) -> RoadmapReport {
        RoadmapReport(activeFiles: ["net.md": body], shippedFiles: [:])
    }

    @Test("a blocked item's two lines are read after its prose, a wrapped one joined, and raise no warning")
    func linesAreRead() throws {
        // Given/When: a blocked item with prose, then its lines, the first on two lines of the file.
        let report = Self.report(Self.blocked)
        let item = try #require(report.active.first?.openItems.first)

        // Then: each label carries its whole text, markdown stripped, and nothing is wrong.
        #expect(item.labelledLines == [
            RoadmapItemLine(label: .waitsOn, text: "the fourth app, at a pin that carries snapshot-record."),
            RoadmapItemLine(label: .doneWhen, text: "one module is recorded there and verified.")
        ])
        #expect(report.warnings.isEmpty)
        #expect(report.warningLines.isEmpty)
    }

    @Test("a blocked item with neither line gets one warning for each, a question too, and the hint")
    func withoutLines() {
        // Given/When: a blocked question whose prose says both things, and which carries an owner item's line.
        let report = Self.report("""
        # Net
        - [ ] `blocked` **Move it?** Waits on a run. Done when it passes.
          - *Owed:* a run.
        """)

        // Then: two warnings in the order of the lines, then a hint no wider than any other line.
        #expect(report.warnings == [
            "net:2: blocked item needs `- *Waits on:* <the item, board, app, run or person it waits on>` — Move it?",
            "net:2: blocked item needs `- *Done when:* <what is seen when it closes>` — Move it?"
        ])
        #expect(report.warningLines.last?.contains("blocked items: Waits on, Done when") == true)
        #expect(report.warningLines.allSatisfy { $0.count <= RoadmapHeadline.lineWidth })
    }

    @Test("a blocked item that lacks one line is warned of that line alone", arguments: RoadmapItemForm.blocked.labels)
    func withoutOneLine(missing: RoadmapItemLabel) {
        // Given: a blocked item with both labels, one of them with no text.
        let lines = RoadmapItemForm.blocked.labels.map { "  - *\($0.rawValue)*" + ($0 == missing ? "" : " a text") }

        // When: the board is read.
        let report = Self.report((["- [ ] `blocked` **Run it.**"] + lines).joined(separator: "\n"))

        // Then: only that line is missing.
        #expect(report.warnings == ["net:1: blocked item needs `\(missing.form)` — Run it."])
    }

    @Test("a blocked item's lines out of order, or one written twice, are a warning", arguments: [
        ["*Done when:* it passes", "*Waits on:* a run"],
        ["*Waits on:* a run", "*Waits on:* an app", "*Done when:* it passes"]
    ])
    func outOfOrder(lines: [String]) {
        // Given/When: a blocked item with both labels, not once each in the order of the rule.
        let report = Self.report("- [ ] `blocked` **Run it.**\n" + lines.map { "  - \($0)" }.joined(separator: "\n"))

        // Then: one warning names the order.
        #expect(report.warnings == [
            "net:1: blocked item needs its lines once each, in the order Waits on, Done when — Run it."
        ])
    }

    @Test("--open prints a blocked item's lines under its headline, in the headlines' column, cut to the width")
    func openPrintsLines() throws {
        // Given: a blocked item, and on a board with a longer name one whose first line is too long to print.
        let long = String(repeating: "word word word\n    ", count: 20)
        let report = RoadmapReport(activeFiles: [
            "net.md": Self.blocked,
            "store.md": "- [ ] `blocked` **Run it.**\n  - *Waits on:* \(long)\n  - *Done when:* it passes."
        ], shippedFiles: [:])

        // When: the open view is rendered.
        let lines = report.openLines
        let cut = try #require(lines.first { $0.contains("Waits on: word") })

        // Then: the lines stand under their own item, and the long one ends at the width in an ellipsis.
        #expect(Array(lines.dropFirst(2)) == [
            "",
            "blocked — waits on another item or board  (2)",
            "  net    FEAT-0001.5, in a run — No tvOS picture has been recorded.",
            "         Waits on: the fourth app, at a pin that carries snapshot-record.",
            "         Done when: one module is recorded there and verified.",
            "  store  Run it.",
            cut,
            "         Done when: it passes.",
            "",
            "2 open items on 2 active boards"
        ])
        #expect(cut.hasPrefix("         Waits on: word word word word"))
        #expect(cut.count == RoadmapHeadline.lineWidth)
        #expect(cut.hasSuffix("…"))
    }
}
