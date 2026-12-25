//
//  MarkdownLinkCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("Markdown link check")
struct MarkdownLinkCheckTests {
    /// The files and folders that exist, relative to the repo root.
    private static let existing: Set<String> = [
        "documentation/specs/a.md",
        "documentation/specs",
        "documentation/img/shot.png",
        "documentation/notes with space.md",
        "AGENTS.md"
    ]

    private static func findings(_ text: String, in path: String = "documentation/roadmap/b.md") -> [MarkdownFinding] {
        MarkdownLinkCheck.findings(path: path, text: text) { existing.contains($0) }
    }

    @Test("a relative link to a missing file is reported with its line, target and source line")
    func deadLink() {
        // Given: a file whose second line links a file that does not exist.
        let text = "# B\nSee [gone](../specs/gone.md) and [a](../specs/a.md)."

        // When: the file is checked.
        let findings = Self.findings(text)

        // Then: only the missing target is reported, on line 2.
        #expect(findings == [MarkdownFinding(line: 2,
                                             message: "dead link → ../specs/gone.md",
                                             text: "See [gone](../specs/gone.md) and [a](../specs/a.md).")])
    }

    @Test("a run in which only the span pass failed ends on a line that says it failed")
    func closingFailure() {
        // Given/When: a run with span findings and no dead link, one with a dead link, and a clean one.
        let spans = MarkdownLinkCheck.closingFailure(spanFindings: 2, deadLinks: 0)
        let links = MarkdownLinkCheck.closingFailure(spanFindings: 0, deadLinks: 1)

        // Then: both failures have the closing line, with both counts; the clean run has none.
        #expect(spans == "✗ markdown-check failed: 2 span finding(s), 0 dead link(s).")
        #expect(links == "✗ markdown-check failed: 0 span finding(s), 1 dead link(s).")
        #expect(MarkdownLinkCheck.closingFailure(spanFindings: 0, deadLinks: 0) == nil)
    }

    @Test("every link form resolves against the file's folder",
          arguments: [
              "[a](../specs/a.md)",
              "![shot](../img/shot.png)",
              "[a](<../specs/a.md>)",
              "[a](../specs/a.md \"Title\")",
              "[spec]: ../specs/a.md",
              "[a](../specs/a.md#section)",
              "[a](../specs/a.md?plain=1)",
              "[folder](../specs/)",
              "[n](<../notes with space.md>)",
              "[n](../notes%20with%20space.md)",
              "[root](../../AGENTS.md)"
          ])
    func existingTargets(line: String) {
        // Given/When/Then: the target names something that exists once its anchor or query is dropped.
        #expect(Self.findings(line).isEmpty, "\(line) should resolve")
    }

    @Test("each dead form is reported",
          arguments: [
              ("![shot](../img/none.png)", "../img/none.png"),
              ("[a](<../specs/none.md>)", "../specs/none.md"),
              ("[a](../specs/none.md \"Title\")", "../specs/none.md"),
              ("[spec]: ../specs/none.md", "../specs/none.md"),
              ("[a](../specs/none.md#section)", "../specs/none.md#section"),
              ("[up](../../../AGENTS.md)", "../../../AGENTS.md")
          ])
    func deadTargets(line: String, target: String) {
        // Given/When: one dead target written in one of the link forms.
        let findings = Self.findings(line)

        // Then: it is the one finding, quoted as written.
        #expect(findings.map(\.message) == ["dead link → \(target)"])
    }

    @Test("URLs, mailto, root-absolute paths and anchor-only targets are not resolved",
          arguments: [
              "[w](https://example.com/x.md)",
              "[m](mailto:a@b.c)",
              "[r](/x.md)",
              "[s](#section)",
              "[d](doc:Symbol)"
          ])
    func notRelative(line: String) {
        // Given/When/Then: none of these is a relative path, so nothing is looked up.
        #expect(Self.findings(line).isEmpty)
    }

    @Test("links in code spans and fenced blocks are skipped")
    func codeIsSkipped() {
        // Given: a dead link as inline code and inside a fence, and one outside both.
        let text = "Write `[x](none.md)`.\n```\n[y](none.md)\n```\n[z](none.md)"

        // When: the file is checked.
        let findings = Self.findings(text)

        // Then: only the plain link on line 5 is reported.
        #expect(findings.map(\.line) == [5])
    }

    @Test("a DocC page's bare resource names are DocC's to resolve, its paths are still checked")
    func doccResources() {
        // Given: a catalog page with a resource image and a path link, neither of which exists.
        let text = "![Flow](load-flow)\n[spec](../../../documentation/specs/none.md)"

        // When: the page is checked.
        let findings = Self.findings(text, in: "Projects/Kit/Sources/Kit.docc/Kit.md")

        // Then: only the path link is reported.
        #expect(findings.map(\.line) == [2])
    }

    @Test("a converter's output in a folder named after its document is skipped",
          arguments: ["documentation/reference/x.pdf/markdown.md", "documentation/reference/y.png/markdown.md"])
    func convertedDocuments(path: String) {
        // Given/When/Then: the combined page's bare image names are not checked.
        #expect(Self.findings("![img-0.jpeg](img-0.jpeg)", in: path).isEmpty)
    }

    @Test("the summary passes with no findings and counts them otherwise")
    func summary() {
        // Given/When/Then: both shapes of the closing line.
        #expect(MarkdownLinkCheck.summary(findings: 0, filesWithFindings: 0, files: 3) ==
            ["Markdown link check passed: 3 file(s)"])
        #expect(MarkdownLinkCheck.summary(findings: 2, filesWithFindings: 1, files: 3) ==
            ["Markdown link check failed: 2 dead link(s) in 1 of 3 file(s)."])
    }
}
