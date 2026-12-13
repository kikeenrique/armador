//
//  MarkdownSpanCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The Markdown span check over one file's text, and the lines it prints.
///
/// `MarkdownBlockScanner` splits the text into paragraphs of inline text, `MarkdownInlineParser`
/// matches code spans and emphasis by CommonMark's delimiter algorithm, and a matched span that
/// closes on a later line flags each line it is open at the end of when the next line is indented.
/// The parser's unmatched runs and `MarkdownListShapeScanner`'s list shapes add the other findings.
/// What each kind means: `specs/build-and-commands.md` § Style, docs, housekeeping.
public enum MarkdownSpanCheck {
    /// Per source line (0-based), what the passes found there before they are ordered.
    struct Collected {
        var kindAtLine: [Int: MarkdownSpanKind] = [:]
        var codeFindingAtLine: [Int: String] = [:]
        var unmatchedAtLine: [Int: [MarkdownUnmatchedDelimiter]] = [:]
        var shapeAtLine: [Int: [String]] = [:]

        var flaggedLines: [Int] {
            var flagged = Set(kindAtLine.keys).union(codeFindingAtLine.keys)
            flagged.formUnion(Set(unmatchedAtLine.keys).union(shapeAtLine.keys))
            return flagged.sorted()
        }
    }

    static let escapeAdvice = "write it as escaped backticks in plain text (\\`\\`Symbol\\`\\`, \\`\\`\\`bash)"

    /// The summary pointer to where every finding kind is explained.
    static let guidance =
        "What each kind means and how to fix it: documentation/specs/build-and-commands.md § Style, docs, housekeeping."

    /// Every finding in `text`, by line; within a line: list shape, open span, code span, unmatched runs.
    /// `isDocC`: a DocC catalog page, where a double-backtick span is DocC's symbol-link syntax.
    public static func findings(in text: String, isDocC: Bool) -> [MarkdownFinding] {
        let lines = text.split(separator: "\n", omittingEmptySubsequences: false)
            .map { $0.hasSuffix("\r") ? $0.dropLast() : $0 }
        var collected = Collected()
        for paragraph in MarkdownBlockScanner(lines: lines).paragraphs() {
            collect(paragraph, lines: lines, isDocC: isDocC, into: &collected)
        }
        for finding in MarkdownListShapeScanner(lines: lines).findings() {
            collected.shapeAtLine[finding.line, default: []].append(finding.message)
        }

        var findings: [MarkdownFinding] = []
        for line in collected.flaggedLines {
            let text = String(lines[line])
            var messages = collected.shapeAtLine[line, default: []]
            if let kind = collected.kindAtLine[line] {
                messages.append("\(kind.rawValue) span open at end of line before an indented line")
            }
            if let message = collected.codeFindingAtLine[line] {
                messages.append(message)
            }
            messages += collected.unmatchedAtLine[line, default: []].map(\.message)
            findings += messages.map { MarkdownFinding(line: line + 1, message: $0, text: text) }
        }
        return findings
    }

    /// One paragraph's spans and unmatched runs, recorded by line.
    static func collect(_ paragraph: MarkdownParagraph, lines: [Substring], isDocC: Bool, into collected: inout Collected) {
        let result = MarkdownInlineParser(scalars: paragraph.scalars,
                                          lineOf: paragraph.lineOf,
                                          columnOf: paragraph.columnOf).parse()
        for delimiter in result.unmatched {
            collected.unmatchedAtLine[delimiter.line, default: []].append(delimiter)
        }
        for span in result.spans where span.isBlankCode {
            collected.codeFindingAtLine[span.startLine] = "empty code span — an inner backtick run closed the outer one; " +
                escapeAdvice
        }
        for span in result.spans where span.openingRun > 1 && !span.isBlankCode && !isDocC {
            collected.codeFindingAtLine[span.startLine] = "backtick-in-code — a code span opened by \(span.openingRun) " +
                "backticks; Xcode's preview has no longer-run code spans: " + escapeAdvice
        }
        for span in result.spans where span.startLine < span.endLine {
            for line in span.startLine ..< span.endLine {
                let next = MarkdownLine.strippingBlockQuote(lines[line + 1])
                guard next.first == " " || next.first == "\t" else {
                    continue
                }
                if let existing = collected.kindAtLine[line], existing.priority <= span.kind.priority {
                    continue
                }
                collected.kindAtLine[line] = span.kind
            }
        }
    }

    /// Whether `path` is a page of a DocC catalog.
    public static func isDocC(path: String) -> Bool {
        path.contains(".docc/")
    }

    /// The two printed lines of each finding: `<file>:<line>: <message>`, then the source line,
    /// trimmed of spaces and tabs, indented four spaces.
    public static func reportLines(file: String, findings: [MarkdownFinding]) -> [String] {
        findings.flatMap { finding in
            [
                "\(file):\(finding.line): \(finding.message)",
                "    \(finding.text.trimmingCharacters(in: .whitespaces))"
            ]
        }
    }

    /// The closing summary: a pass over `files` files, or a failure with its counts and the guidance line.
    public static func summary(findings: Int, filesWithFindings: Int, files: Int) -> [String] {
        guard findings > 0 else {
            return ["Markdown span check passed: \(files) file(s)"]
        }
        return [
            "Markdown span check failed: \(findings) finding(s) in \(filesWithFindings) of \(files) file(s).",
            guidance
        ]
    }
}
