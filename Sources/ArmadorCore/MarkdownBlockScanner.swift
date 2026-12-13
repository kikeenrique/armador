//
//  MarkdownBlockScanner.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Splits a file into its inline paragraphs, leaving out every block that is not inline text:
/// fenced and indented code, HTML blocks and comments, headings, breaks, table rows, front matter
/// and link definitions. A blank line or a new list item ends a paragraph.
struct MarkdownBlockScanner {
    /// What the scan carries from one line to the next.
    struct State {
        var paragraphs: [MarkdownParagraph] = []
        var paragraph = MarkdownParagraph()
        var listContentIndent: Int?
        var fence: MarkdownFence?
        var inHTMLBlock = false
        var inHTMLComment = false

        /// Ends the current paragraph, keeping it when it holds any text.
        mutating func flush() {
            if !paragraph.isEmpty {
                paragraphs.append(paragraph)
            }
            paragraph = MarkdownParagraph()
        }
    }

    let lines: [Substring]

    func paragraphs() -> [MarkdownParagraph] {
        var state = State()
        for index in frontMatterEnd() ..< lines.count {
            read(line: index, into: &state)
        }
        state.flush()
        return state.paragraphs
    }

    /// Reads one source line into the scan.
    func read(line index: Int, into state: inout State) {
        let content = MarkdownLine.strippingBlockQuote(lines[index])
        let trimmed = content.drop { $0 == " " || $0 == "\t" }
        if skipsInsideOpenBlock(trimmed, state: &state) || skipsBlockLine(content, trimmed, state: &state) {
            return
        }
        if let item = MarkdownLine.listItem(content), interrupts(item, state.paragraph) {
            state.flush()
            state.listContentIndent = item.contentIndent
            state.paragraph.listMarkerIndent = item.markerIndent
            if !item.content.allSatisfy(\.isWhitespace) {
                state.paragraph.append(item.content, line: index, in: lines[index])
            }
            return
        }
        if state.paragraph.isEmpty, let contentIndent = state.listContentIndent,
           MarkdownLine.indentWidth(content) < contentIndent {
            state.listContentIndent = nil
        }
        state.paragraph.append(trimmed, line: index, in: lines[index])
    }

    /// Whether the line belongs to an open fence, HTML comment or HTML block, or is blank (which
    /// ends the paragraph and any HTML block).
    func skipsInsideOpenBlock(_ trimmed: Substring, state: inout State) -> Bool {
        if let open = state.fence {
            if MarkdownLine.closes(open, trimmed) {
                state.fence = nil
            }
            return true
        }
        if state.inHTMLComment {
            state.inHTMLComment = !trimmed.contains("-->")
            return true
        }
        if trimmed.allSatisfy(\.isWhitespace) {
            state.flush()
            state.inHTMLBlock = false
            return true
        }
        return state.inHTMLBlock
    }

    /// Whether the line is a block that holds no inline text: indented code, a fence, an HTML
    /// comment or block, a heading, a break, a table row or a link definition.
    func skipsBlockLine(_ content: Substring, _ trimmed: Substring, state: inout State) -> Bool {
        let indent = MarkdownLine.indentWidth(content)
        if state.paragraph.isEmpty, indent >= (state.listContentIndent ?? 0) + 4 {
            return true // indented code block
        }
        if let open = MarkdownLine.openingFence(trimmed) {
            state.flush()
            state.fence = open
            return true
        }
        if trimmed.hasPrefix("<!--") {
            state.flush()
            state.inHTMLComment = !trimmed.dropFirst(4).contains("-->")
            return true
        }
        if state.paragraph.isEmpty, MarkdownLine.startsHTMLBlock(trimmed) {
            state.inHTMLBlock = true
            return true
        }
        if MarkdownLine.isHeading(trimmed) || MarkdownLine.isBreak(trimmed) || trimmed.hasPrefix("|") {
            state.flush()
            return true
        }
        return state.paragraph.isEmpty && MarkdownLine.isLinkDefinition(trimmed)
    }

    /// Whether a list marker starts a new block here or is lazy continuation text.
    func interrupts(_ item: MarkdownListItem, _ paragraph: MarkdownParagraph) -> Bool {
        if paragraph.isEmpty {
            return true
        }
        if item.content.allSatisfy(\.isWhitespace) {
            return false
        }
        if item.isOrdered, item.number != 1 {
            guard let markerIndent = paragraph.listMarkerIndent else {
                return false
            }
            return item.markerIndent <= markerIndent
        }
        return true
    }

    /// The first line after a leading `---` … `---` front-matter block.
    func frontMatterEnd() -> Int {
        guard lines.first == "---" else {
            return 0
        }
        for index in 1 ..< lines.count where lines[index] == "---" || lines[index] == "..." {
            return index + 1
        }
        return 0
    }
}
