//
//  MarkdownSpanCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `markdown-check`: every rule it enforces, each with a passing and a failing case, and the exact
/// lines it prints.
enum MarkdownSpanCheckTests {
    @Suite("markdown-check — spans open before an indented line")
    struct OpenSpans {
        @Test("a span still open at a line end before an indented line is reported, by kind",
              arguments: [
                  ("**bold", "bold** after", "bold"),
                  ("*italic", "italic* after", "italic"),
                  ("`code", "code` after", "code"),
                  ("~~struck", "struck~~ after", "strikethrough")
              ])
        func reported(opening: String, closing: String, kind: String) {
            // Given: a list item whose span opens on its first line and closes on the indented second.
            let text = "- An item with \(opening)\n  \(closing)\n"

            // When: the file is checked.
            let findings = MarkdownSpanCheck.findings(in: text, isDocC: false)

            // Then: the first line carries one finding naming the span's kind.
            #expect(findings == [MarkdownFinding(line: 1,
                                                 message: "\(kind) span open at end of line before an indented line",
                                                 text: "- An item with \(opening)")])
        }

        @Test("the same span over a column-0 continuation is not reported")
        func columnZeroContinuation() {
            // Given: a paragraph whose bold span closes on an unindented next line.
            let text = "A paragraph with **bold\nthat closes** at column 0.\n"

            // When/Then: nothing is reported.
            #expect(messages(text).isEmpty)
        }

        @Test("a span inside fenced code is never read")
        func fencedCode() {
            // Given: an open span inside a fence, followed by an indented line.
            let text = "```swift\nlet x = \"**open\"\n    indented\n```\n"

            // When/Then: nothing is reported.
            #expect(messages(text).isEmpty)
        }
    }

    @Suite("markdown-check — code spans")
    struct CodeSpans {
        @Test("a code span opened by two backticks is backtick-in-code outside a DocC catalog")
        func backtickInCode() {
            // Given: a double-backtick span in an ordinary page.
            let text = "Use ``Symbol`` here.\n"

            // When/Then: one backtick-in-code finding with the escape advice.
            #expect(messages(text) == [
                "backtick-in-code — a code span opened by 2 backticks; Xcode's preview has no longer-run code " +
                    "spans: write it as escaped backticks in plain text (\\`\\`Symbol\\`\\`, \\`\\`\\`bash)"
            ])
        }

        @Test("a double-backtick span in a DocC catalog is a symbol link, not a finding")
        func doccSymbolLink() {
            // Given: the same span on a page whose path holds `.docc/`.
            let text = "Use ``Symbol`` here.\n"

            // When/Then: the catalog is recognised and nothing is reported.
            #expect(MarkdownSpanCheck.isDocC(path: "Projects/Kit/Sources/Kit.docc/Kit.md"))
            #expect(!MarkdownSpanCheck.isDocC(path: "documentation/specs/x.md"))
            #expect(messages(text, isDocC: true).isEmpty)
        }

        @Test("a code span holding only whitespace is an empty code span, even in a catalog")
        func emptyCodeSpan() {
            // Given: `` `x` `` written with single backticks: the inner run closes the outer, leaving a blank span.
            let text = "An empty ` `x` ` span.\n"

            // When/Then: the empty-span finding, in a catalog too.
            let expected = "empty code span — an inner backtick run closed the outer one; write it as escaped " +
                "backticks in plain text (\\`\\`Symbol\\`\\`, \\`\\`\\`bash)"
            #expect(messages(text, isDocC: true) == [expected])
        }

        @Test("an ordinary one-backtick code span is fine")
        func ordinaryCodeSpan() {
            // Given/When/Then: a plain code span reports nothing.
            #expect(messages("Run `mise run build` first.\n").isEmpty)
        }

        @Test("a backtick run with no closing run of its length is reported with length and column")
        func strayBacktickRun() {
            // Given: a lone triple backtick in prose.
            let text = "A lone ``` in prose.\n"

            // When/Then: the unmatched-run finding names its length and 1-based column.
            #expect(messages(text) == [
                "unmatched backtick run (length 3) at column 8 — no closing run of that length in its paragraph; " +
                    "Xcode may open a code span there"
            ])
        }
    }

    @Suite("markdown-check — unmatched delimiters")
    struct Unmatched {
        @Test("a delimiter run CommonMark leaves without a partner is reported with its column",
              arguments: [
                  ("An opener *without a partner.", "*", 11),
                  ("A closer without one** here.", "**", 21),
                  ("A ~~strike without its end.", "~~", 3),
                  ("An _opener alone.", "_", 4)
              ])
        func reported(line: String, marker: String, column: Int) {
            // Given/When: a paragraph with one stray run.
            let found = messages(line + "\n")

            // Then: one finding naming the marker and its column.
            #expect(found == [
                "unmatched `\(marker)` at column \(column) — no partner in its paragraph; Xcode may pair it with a later marker"
            ])
        }

        @Test("runs that are a delimiter in no renderer are not reported",
              arguments: ["3 * 4 is twelve.", "a snake_case_name here.", "\\*escaped\\* stars.", "Paired **bold** and *it*."])
        func notReported(line: String) {
            // Given/When/Then: spaced, intraword, escaped or matched runs report nothing.
            #expect(messages(line + "\n").isEmpty)
        }
    }

    @Suite("markdown-check — list shapes")
    struct ListShapes {
        @Test("a line 4+ columns past its item's content column is an indent finding")
        func indent() {
            // Given: an item whose continuation is indented six columns (content column 2).
            let text = "- An item\n      indented far.\n"

            // When: the file is checked.
            let findings = MarkdownSpanCheck.findings(in: text, isDocC: false)

            // Then: one indent finding on line 2, naming the excess and the content column.
            #expect(findings == [MarkdownFinding(
                line: 2,
                message: "indent — line indented 4 columns past its list item's content column (2) — CommonMark " +
                    "reads it as an indented code block after a blank line, or as lazy text whose marker stays " +
                    "literal; indent it to the content column",
                text: "      indented far."
            )])
        }

        @Test("a continuation at the content column is fine")
        func contentColumn() {
            // Given/When/Then: a correctly indented continuation reports nothing.
            #expect(messages("- An item\n  continued here.\n").isEmpty)
        }

        @Test("a wrapped prose line starting with + or 0. is a marker finding",
              arguments: [("+ ", "(Xcode and GitHub)"), ("0. ", "(Xcode)")])
        func marker(lead: String, renderers: String) {
            // Given: an item that wraps twice, the second wrap starting with the marker.
            let text = "- An item whose prose goes on\n  and wraps once more\n  \(lead)starts a list nobody meant.\n"

            // When/Then: one marker finding on line 3.
            let findings = MarkdownSpanCheck.findings(in: text, isDocC: false)
            #expect(findings.map(\.line) == [3])
            #expect(findings.map(\.message) == [
                "marker — wrapped line starts with `\(lead)` — it starts a list nobody meant \(renderers); " +
                    "rewrap so the marker is not first"
            ])
        }

        @Test("a real sublist after the item's first line is not a marker finding")
        func realSublist() {
            // Given/When/Then: a + sublist directly under its parent item reports nothing.
            #expect(messages("- Parent item\n  + child item\n").isEmpty)
        }
    }

    @Suite("markdown-check — what it prints")
    struct Output {
        @Test("each finding prints as file:line: message, then the trimmed source line indented four spaces")
        func reportLines() {
            // Given: one finding on an indented line.
            let finding = MarkdownFinding(line: 7, message: "bold span open", text: "  - **x")

            // When: the lines are rendered for a file.
            let lines = MarkdownSpanCheck.reportLines(file: "docs/a.md", findings: [finding])

            // Then: the grep-able location line and the source line.
            #expect(lines == ["docs/a.md:7: bold span open", "    - **x"])
        }

        @Test("the summary is one pass line, or a count and the guidance line")
        func summary() {
            // Given/When: a clean run and a failing one.
            let pass = MarkdownSpanCheck.summary(findings: 0, filesWithFindings: 0, files: 560)
            let fail = MarkdownSpanCheck.summary(findings: 3, filesWithFindings: 2, files: 10)

            // Then: the pass line, or the counts and the pointer to the spec that explains each kind.
            #expect(pass == ["Markdown span check passed: 560 file(s)"])
            #expect(fail == [
                "Markdown span check failed: 3 finding(s) in 2 of 10 file(s).",
                "What each kind means and how to fix it: documentation/specs/build-and-commands.md § Style, docs, housekeeping."
            ])
        }
    }

    @Suite("markdown-check — input files")
    struct Input {
        /// A fresh, empty directory under the system temporary directory.
        static func scratchDirectory() throws -> URL {
            let directory = FileManager.default
                .temporaryDirectory
                .appendingPathComponent("markdown-check-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            return directory
        }

        @Test("git ls-files -z output splits on NUL")
        func tracked() {
            // Given/When/Then: the NUL-separated list becomes paths.
            #expect(MarkdownSpanCheckFiles.gitArguments == ["ls-files", "-z", "--", "*.md"])
            #expect(MarkdownSpanCheckFiles.tracked(gitOutput: "a.md\0dir/b.md\0") == ["a.md", "dir/b.md"])
        }

        @Test("a directory argument is its *.md files, sorted; a file is kept as given; a missing path throws")
        func files() throws {
            // Given: a directory with two Markdown files and one other file.
            let directory = FileManager.default
                .temporaryDirectory
                .appendingPathComponent("markdown-check-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: directory.appendingPathComponent("sub"),
                                                    withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: directory) }
            for name in ["z.md", "sub/a.md", "note.txt"] {
                try Data("x\n".utf8).write(to: directory.appendingPathComponent(name))
            }

            // When: the directory (with a trailing slash) and a file are listed.
            let files = try MarkdownSpanCheckFiles.files(in: [directory.path + "/", directory.path + "/note.txt"])

            // Then: the Markdown files under it, sorted, then the file argument as given.
            #expect(files == [directory.path + "/sub/a.md", directory.path + "/z.md", directory.path + "/note.txt"])
            #expect(throws: MarkdownSpanCheckError.noSuchFile("nope.md")) {
                try MarkdownSpanCheckFiles.files(in: ["nope.md"])
            }
            #expect(MarkdownSpanCheckError.noSuchFile("nope.md").message == "markdown-check: no such file: nope.md")
            #expect(MarkdownSpanCheckError.noSuchFile("nope.md").exitCode == 2)
        }

        @Test("a listed path with no file behind it is skipped, and the files that exist are still read")
        func missingTrackedFileSkipped() throws {
            // Given: one Markdown file on disk, and a listed path deleted from the working tree.
            let directory = try Self.scratchDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let present = directory.appendingPathComponent("present.md")
            try Data("# Present\n".utf8).write(to: present)
            let deleted = directory.appendingPathComponent("deleted.md").path

            // When: both are read, the deleted one first.
            let texts = try MarkdownSpanCheckFiles.texts(of: [deleted, present.path])

            // Then: only the existing file comes back, with its text; nothing throws.
            #expect(texts.map(\.path) == [present.path])
            #expect(texts.map(\.text) == ["# Present\n"])
        }

        @Test("a file that exists but is not UTF-8 still throws unreadable")
        func nonUTF8Throws() throws {
            // Given: a .md file whose bytes are not valid UTF-8.
            let directory = try Self.scratchDirectory()
            defer { try? FileManager.default.removeItem(at: directory) }
            let binary = directory.appendingPathComponent("binary.md")
            try Data([0xFF, 0xFE, 0xC3, 0x28]).write(to: binary)

            // When/Then: reading it throws the unreadable error, exit 2.
            #expect(throws: MarkdownSpanCheckError.unreadable(binary.path)) {
                try MarkdownSpanCheckFiles.texts(of: [binary.path])
            }
            #expect(MarkdownSpanCheckError.unreadable(binary.path).exitCode == 2)
        }
    }

    /// The findings' messages for `text`, outside a DocC catalog unless said.
    static func messages(_ text: String, isDocC: Bool = false) -> [String] {
        MarkdownSpanCheck.findings(in: text, isDocC: isDocC).map(\.message)
    }
}
