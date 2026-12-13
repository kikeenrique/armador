//
//  MarkdownListShapeScanner.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// List-item lines that do not nest the way they look: `indent`, a line 4+ columns past its item's
/// content column (CommonMark reads it as indented code after a blank line, or as lazy text whose
/// marker stays literal), and `marker`, a wrapped prose line starting `+ ` or `0. ` (a list nobody
/// meant).
struct MarkdownListShapeScanner {
    /// What the scan carries from one line to the next.
    struct State {
        var findings: [(line: Int, message: String)] = []
        /// The open list items' content columns, outermost first.
        var contentIndents: [Int] = []
        var fence: MarkdownFence?
        var previousBlank = true
        var previousWasProse = false
    }

    let lines: [Substring]

    /// The `indent` finding's message.
    static func indentMessage(indent: Int, itemIndent: Int) -> String {
        "indent — line indented \(indent - itemIndent) columns past its list item's " +
            "content column (\(itemIndent)) — CommonMark reads it as an indented code block after a " +
            "blank line, or as lazy text whose marker stays literal; indent it to the content column"
    }

    /// The `marker` finding's message.
    static func markerMessage(lead: String) -> String {
        "marker — wrapped line starts with `\(lead)` — it starts a list nobody meant " +
            "(Xcode\(lead == "+ " ? " and GitHub" : "")); rewrap so the marker is not first"
    }

    /// `(0-based line, message)` pairs, in line order.
    func findings() -> [(line: Int, message: String)] {
        var state = State()
        for index in MarkdownBlockScanner(lines: lines).frontMatterEnd() ..< lines.count {
            read(line: index, into: &state)
        }
        return state.findings
    }

    /// Reads one source line into the scan.
    func read(line index: Int, into state: inout State) {
        let content = MarkdownLine.strippingBlockQuote(lines[index])
        let trimmed = content.drop { $0 == " " || $0 == "\t" }
        if let open = state.fence {
            if MarkdownLine.closes(open, trimmed) {
                state.fence = nil
            }
            return
        }
        if trimmed.allSatisfy(\.isWhitespace) {
            state.previousBlank = true
            state.previousWasProse = false
            return
        }
        defer { state.previousBlank = false }
        if let open = MarkdownLine.openingFence(trimmed) {
            state.fence = open
            state.previousWasProse = false
            return
        }
        if MarkdownLine.isHeading(trimmed) || MarkdownLine.isBreak(trimmed) {
            state.contentIndents = []
            state.previousWasProse = false
            return
        }
        readText(line: index, content: content, trimmed: trimmed, into: &state)
    }

    /// Reads a line of text — prose, a list item or a table row — once fences, blanks, headings and
    /// breaks are out of the way.
    func readText(line index: Int, content: Substring, trimmed: Substring, into state: inout State) {
        let indent = MarkdownLine.indentWidth(content)
        let item = MarkdownLine.listItem(content)
        if state.previousBlank || item != nil {
            while let last = state.contentIndents.last, indent < last {
                state.contentIndents.removeLast()
            }
        }
        if let itemIndent = state.contentIndents.last, indent >= itemIndent + 4 {
            state.findings.append((index, Self.indentMessage(indent: indent, itemIndent: itemIndent)))
            state.previousWasProse = true
            return
        }
        if !state.contentIndents.isEmpty, state.previousWasProse, let lead = MarkdownLine.unintendedMarker(trimmed) {
            state.findings.append((index, Self.markerMessage(lead: lead)))
        }
        if let item, !(state.previousWasProse && item.isOrdered && item.number == 0) {
            state.contentIndents.append(item.contentIndent)
            state.previousWasProse = false
            return
        }
        if indent == 0, state.previousBlank {
            state.contentIndents = []
        }
        state.previousWasProse = !trimmed.hasPrefix("|")
    }
}
