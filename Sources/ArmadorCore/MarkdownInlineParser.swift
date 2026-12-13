//
//  MarkdownInlineParser.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The inline pass over one paragraph: code spans first (a backtick run closes only at the next run
//  of the SAME length), then emphasis matched by CommonMark's delimiter algorithm (flanking rules,
//  `_` not intraword, the rule of 3; a `~~` run flanks like `*` and pairs only with another `~~`) —
//  `MarkdownInlineParser+Emphasis.swift`. Escapes, autolinks, inline HTML and link destinations are
//  stepped over, never read as delimiters (`MarkdownInlineParser+Scanning.swift`).
//

/// Finds the inline spans of one paragraph: code spans, then emphasis outside them.
struct MarkdownInlineParser {
    /// What the left-to-right pass collects before emphasis is matched.
    struct Scan {
        var spans: [MarkdownSpan] = []
        var delimiters: [MarkdownDelimiter] = []
        var strayBackticks: [MarkdownUnmatchedDelimiter] = []
    }

    let scalars: [Unicode.Scalar]
    let lineOf: [Int]
    let columnOf: [Int]

    func parse() -> MarkdownInlineResult {
        var scan = Scan()
        var index = 0
        while index < scalars.count {
            index = step(at: index, into: &scan)
        }
        scan.spans.append(contentsOf: emphasisSpans(&scan.delimiters))
        return MarkdownInlineResult(spans: scan.spans, unmatched: scan.strayBackticks + unmatched(in: scan.delimiters))
    }

    /// Reads what starts at `index` and returns where the next read starts.
    func step(at index: Int, into scan: inout Scan) -> Int {
        let count = scalars.count
        switch scalars[index] {
        case "\\":
            return index + (index + 1 < count && MarkdownScalar.isASCIIPunctuation(scalars[index + 1]) ? 2 : 1)
        case "`":
            return codeSpan(at: index, into: &scan)
        case "<":
            return (tagEnd(from: index) ?? index) + 1
        case "]":
            if index + 1 < count, scalars[index + 1] == "(", let close = linkDestinationEnd(from: index + 1) {
                return close + 1
            }
            return index + 1
        case "*",
             "_":
            let run = runLength(at: index)
            scan.delimiters.append(delimiter(at: index, length: run))
            return index + run
        case "~":
            // GFM strikethrough: only a double-tilde run is a delimiter here, and it flanks like `*`.
            let run = runLength(at: index)
            if run == 2 {
                scan.delimiters.append(delimiter(at: index, length: run))
            }
            return index + run
        default:
            return index + 1
        }
    }

    /// The code span opened by the backtick run at `index`, or the run as a stray literal.
    func codeSpan(at index: Int, into scan: inout Scan) -> Int {
        let run = runLength(at: index)
        guard let close = closingBacktickRun(length: run, from: index + run) else {
            // Literal in CommonMark, but Xcode has opened a code span at such a run.
            scan.strayBackticks.append(MarkdownUnmatchedDelimiter(marker: String(repeating: "`", count: run),
                                                                  line: lineOf[index],
                                                                  column: columnOf[index]))
            return index + run
        }
        let isBlank = scalars[(index + run) ..< close].allSatisfy(\.properties.isWhitespace)
        scan.spans.append(MarkdownSpan(kind: .code,
                                       startLine: lineOf[index],
                                       endLine: lineOf[close],
                                       isBlankCode: isBlank,
                                       openingRun: run))
        return close + run
    }
}
