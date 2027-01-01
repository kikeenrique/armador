//
//  RoadmapOwnerItemTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("Roadmap owner items")
struct RoadmapOwnerItemTests {
    private static let decision = """
    - [ ] `owner` **FEAT-0001.3 — Does the app move to the fork?** Seen: the upstream library
      draws no tvOS picture.
      - *If yes:* the `Package.swift` changes, and the
        references are verified again.
      - *Cost:* one snapshot run, from laia-LLM.
      - *Recommended:* Yes, before a tvOS picture is recorded.
    """

    private static let action = """
    - [ ] `owner` **FEAT-0001.4 — The report goes to Apple.**
      - *Owed:* file the feedback, which
        unblocks `FEAT-0001.5`.
    """

    private static func report(_ body: String, slug: String = "net") -> RoadmapReport {
        RoadmapReport(activeFiles: ["\(slug).md": body], shippedFiles: [:])
    }

    @Test("a decision's three lines are read after its prose, a wrapped one joined")
    func decisionIsRead() throws {
        // Given/When: a question with prose, then its three lines, the first on two lines of the file.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: Self.decision, shipped: false).openItems.first)

        // Then: each label carries its whole text, markdown stripped, and nothing is wrong.
        #expect(item.isQuestion)
        #expect(item.ownerLines == [
            RoadmapOwnerLine(label: .ifYes, text: "the Package.swift changes, and the references are verified again."),
            RoadmapOwnerLine(label: .cost, text: "one snapshot run, from laia-LLM."),
            RoadmapOwnerLine(label: .recommended, text: "Yes, before a tvOS picture is recorded.")
        ])
        #expect(item.ownerProblems.isEmpty)
    }

    @Test("an action's owed line is read, a wrapped one joined")
    func actionIsRead() throws {
        // Given/When: a headline that is no question, and its line on two lines of the file.
        let item = try #require(RoadmapBoard.parse(slug: "f", text: Self.action, shipped: false).openItems.first)

        // Then: the line carries its whole text, and nothing is wrong.
        #expect(!item.isQuestion)
        #expect(item.ownerLines == [RoadmapOwnerLine(label: .owed, text: "file the feedback, which unblocks FEAT-0001.5.")])
        #expect(item.ownerProblems.isEmpty)
    }

    @Test("a well-formed item of each form raises no warning and no hint")
    func wellFormedIsQuiet() {
        // Given/When: one board with both forms.
        let report = Self.report(Self.decision + "\n" + Self.action)

        // Then: there is nothing to warn about.
        #expect(report.warnings.isEmpty)
        #expect(report.warningLines.isEmpty)
    }

    @Test("a question with none of its lines gets one warning for each, which says what to write")
    func questionWithoutLines() {
        // Given/When: a question with prose alone.
        let report = Self.report("# Net\n- [ ] `owner` **Move it?** Recommended: yes.")

        // Then: three warnings in the order of the lines, then the hint on the two forms.
        #expect(report.warnings == [
            "net:2: owner question needs `- *If yes:* <what changes>` — Move it?",
            "net:2: owner question needs `- *Cost:* <what it takes, and from whom>` — Move it?",
            "net:2: owner question needs `- *Recommended:* yes|no, <one reason>` — Move it?"
        ])
        #expect(report.warningLines.last?.hasPrefix("  owner items: ") == true)
    }

    @Test("a question that lacks one line is warned of that line alone",
          arguments: [RoadmapOwnerLabel.ifYes, .cost, .recommended])
    func questionWithoutOneLine(missing: RoadmapOwnerLabel) {
        // Given: a question whose lines are all there but one, which is there with no text.
        let lines = RoadmapOwnerLabel.decision.map { "  - *\($0.rawValue)*" + ($0 == missing ? "" : " no, a text") }

        // When: the board is read.
        let report = Self.report((["- [ ] `owner` **Move it?**"] + lines).joined(separator: "\n"))

        // Then: only that line is missing, and the order of the others is right.
        #expect(report.warnings == ["net:1: owner question needs `\(missing.form)` — Move it?"])
    }

    @Test("a question's lines out of order, or one written twice, are a warning", arguments: [
        ["*Cost:* a day", "*If yes:* it moves", "*Recommended:* no, too early"],
        ["*If yes:* it moves", "*Cost:* a day", "*Cost:* two days", "*Recommended:* no, too early"]
    ])
    func questionOutOfOrder(lines: [String]) {
        // Given/When: a question with every label, not once each in the order of the rule.
        let report = Self.report("- [ ] `owner` **Move it?**\n" + lines.map { "  - \($0)" }.joined(separator: "\n"))

        // Then: one warning names the order.
        #expect(report.warnings == [
            "net:1: owner question needs its lines once each, in the order If yes, Cost, Recommended — Move it?"
        ])
    }

    @Test("a recommendation must open with the word yes or no", arguments: [
        ("yes, it is ready", true),
        ("**No**: too early", true),
        ("not yet", false),
        ("wait for the release", false)
    ])
    func recommendationAnswers(text: String, passes: Bool) {
        // Given/When: a question whose recommendation opens with the text.
        let report = Self.report("""
        - [ ] `owner` **Move it?**
          - *If yes:* it moves.
          - *Cost:* a day.
          - *Recommended:* \(text)
        """)

        // Then: anything but the two words is a warning.
        #expect(report.warnings == (passes ? [] : ["net:1: `*Recommended:*` must start with yes or no — Move it?"]))
    }

    @Test("a headline that is no question needs its owed line, whatever else it carries")
    func actionWithoutLine() {
        // Given/When: an action with a decision's line and none of its own.
        let report = Self.report("- [ ] `owner` **File it.**\n  - *Recommended:* yes, file it.")

        // Then: the one warning gives the line to write.
        #expect(report.warnings == [
            "net:1: owner item that is no question needs `- *Owed:* <the action, and what it unblocks>` — File it."
        ])
    }

    @Test("an item's lines are its own, not those of a nested item, an example or the next item")
    func linesOfAnotherItem() {
        // Given: an action with no line, around it three that are not its own.
        let report = Self.report("""
        - [ ] `owner` **Outer.**
          - [ ] `owner` **Inner.**
            - *Owed:* the inner action.
          ```
          - *Owed:* an example.
          ```
        - [ ] `owner` **Next.**
          - *Owed:* the next action.
        """)

        // When/Then: only the outer item is warned about.
        #expect(report.warnings.count == 1)
        #expect(report.warnings.first?.hasPrefix("net:1: owner item that is no question needs ") == true)
    }

    @Test("other states, done items and archived boards are not checked, and their labels mean nothing")
    func otherItemsAreIgnored() {
        // Given: questions with no lines in every other state, one with a label, a done one and an archived one.
        let others = RoadmapItemState.allCases.filter { $0 != .owner }
        let open = others.map { "- [ ] `\($0.rawValue)` **Move it?**\n  - *Cost:* a day." }
        let body = (open + ["- [x] `owner` **Moved?**", "- [x] **Filed.**"]).joined(separator: "\n")
        let report = RoadmapReport(activeFiles: ["net.md": body], shippedFiles: ["old.md": "- [ ] `owner` **Frozen?**"])

        // When/Then: no warning, and the listing prints no labelled line.
        #expect(report.warnings.isEmpty)
        #expect(report.active.flatMap(\.openItems).flatMap(\.ownerLines).isEmpty)
        #expect(!report.openLines.contains { $0.contains("Cost:") })
    }

    @Test("--open prints an owner item's lines under its headline, in the headlines' column")
    func openPrintsLines() {
        // Given: a decision on one board, and on a board with a longer name an action and a ready item.
        let report = RoadmapReport(activeFiles: [
            "net.md": Self.decision,
            "store.md": Self.action + "\n- [ ] `ready` **Ready.**"
        ], shippedFiles: [:])

        // When/Then: the lines stand under their own item, and the other group is as it was.
        #expect(Array(report.openLines.dropFirst(2)) == [
            "",
            "ready — can be done now  (1)",
            "  store  Ready.",
            "",
            "owner — waits on the owner's decision, go, or action  (2)",
            "  net    FEAT-0001.3 — Does the app move to the fork?",
            "         If yes: the Package.swift changes, and the references are verified again.",
            "         Cost: one snapshot run, from laia-LLM.",
            "         Recommended: Yes, before a tvOS picture is recorded.",
            "  store  FEAT-0001.4 — The report goes to Apple.",
            "         Owed: file the feedback, which unblocks FEAT-0001.5.",
            "",
            "3 open items on 2 active boards"
        ])
    }

    @Test("--open holds an owner item's line to the width of a headline's")
    func openCutsLines() throws {
        // Given: an action whose line is wrapped in the file and longer than a printed line.
        let long = String(repeating: "word word word\n    ", count: 20)
        let report = Self.report("- [ ] `owner` **File it.**\n  - *Owed:* \(long)")

        // When: the open view is rendered.
        let line = try #require(report.openLines.first { $0.contains("Owed: ") })

        // Then: one line of exactly the width, ending in an ellipsis.
        #expect(line.hasPrefix("       Owed: word word word word"))
        #expect(line.count == RoadmapHeadline.lineWidth)
        #expect(line.hasSuffix("…"))
    }
}
