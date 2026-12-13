//
//  MarkdownInlineParser+Emphasis.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  CommonMark's "process emphasis" over the paragraph's delimiter runs, and the runs it leaves
//  without a partner.
//

extension MarkdownInlineParser {
    /// The run at `start`, with CommonMark's left/right-flanking rules deciding whether it can open
    /// or close (an `_` run additionally never opens or closes intraword).
    func delimiter(at start: Int, length: Int) -> MarkdownDelimiter {
        let character = scalars[start]
        let previous: Unicode.Scalar? = start > 0 ? scalars[start - 1] : nil
        let next: Unicode.Scalar? = start + length < scalars.count ? scalars[start + length] : nil
        let leftFlanking = !MarkdownScalar.isWhitespace(next) &&
            (!MarkdownScalar.isPunctuation(next) || MarkdownScalar.isWhitespace(previous) ||
                MarkdownScalar.isPunctuation(previous))
        let rightFlanking = !MarkdownScalar.isWhitespace(previous) &&
            (!MarkdownScalar.isPunctuation(previous) || MarkdownScalar.isWhitespace(next) ||
                MarkdownScalar.isPunctuation(next))
        let canOpen: Bool
        let canClose: Bool
        if character == "_" {
            canOpen = leftFlanking && (!rightFlanking || MarkdownScalar.isPunctuation(previous))
            canClose = rightFlanking && (!leftFlanking || MarkdownScalar.isPunctuation(next))
        } else {
            canOpen = leftFlanking
            canClose = rightFlanking
        }
        return MarkdownDelimiter(character: character,
                                 start: start,
                                 length: length,
                                 remaining: length,
                                 canOpen: canOpen,
                                 canClose: canClose)
    }

    /// CommonMark's "process emphasis": each closer, left to right, takes the nearest eligible opener.
    func emphasisSpans(_ delimiters: inout [MarkdownDelimiter]) -> [MarkdownSpan] {
        var spans: [MarkdownSpan] = []
        var openersBottom: [String: Int] = [:]
        var closerIndex = 0

        while closerIndex < delimiters.count {
            let closer = delimiters[closerIndex]
            guard closer.canClose, closer.remaining != 0 else {
                closerIndex += 1
                continue
            }
            let key = "\(closer.character)\(closer.length % 3)\(closer.canOpen)"
            guard let found = opener(for: closerIndex, above: openersBottom[key] ?? -1, in: delimiters) else {
                openersBottom[key] = closerIndex - 1
                if !closer.canOpen {
                    delimiters[closerIndex].remaining = 0
                }
                closerIndex += 1
                continue
            }

            let used = delimiters[found].remaining >= 2 && closer.remaining >= 2 ? 2 : 1
            delimiters[found].remaining -= used
            delimiters[found].consumed += used
            let openPosition = delimiters[found].start + delimiters[found].remaining
            let closePosition = closer.start + closer.length - closer.remaining
            delimiters[closerIndex].remaining -= used
            delimiters[closerIndex].consumed += used
            let kind: MarkdownSpanKind = closer.character == "~" ? .strikethrough : used == 2 ? .bold : .italic
            spans.append(MarkdownSpan(kind: kind,
                                      startLine: lineOf[openPosition],
                                      endLine: lineOf[closePosition]))
            for between in (found + 1) ..< closerIndex {
                delimiters[between].remaining = 0
            }
            if delimiters[closerIndex].remaining == 0 {
                closerIndex += 1
            }
        }
        return spans
    }

    /// The nearest opener below `closerIndex` and above `bottom` that the closer may pair with: same
    /// character, still holding characters, able to open, and not barred by the rule of 3.
    func opener(for closerIndex: Int, above bottom: Int, in delimiters: [MarkdownDelimiter]) -> Int? {
        let closer = delimiters[closerIndex]
        var openerIndex = closerIndex - 1
        while openerIndex > bottom {
            let opener = delimiters[openerIndex]
            if opener.remaining != 0, opener.character == closer.character, opener.canOpen {
                let sum = opener.length + closer.length
                let ruleOfThree = (opener.canClose || closer.canOpen) && sum.isMultiple(of: 3) &&
                    !(opener.length.isMultiple(of: 3) && closer.length.isMultiple(of: 3))
                if !ruleOfThree {
                    return openerIndex
                }
            }
            openerIndex -= 1
        }
        return nil
    }

    /// Every run CommonMark left (wholly or partly) unpaired. Only a run that can neither open nor
    /// close (whitespace both sides, intraword `_`) is skipped: Xcode may pair any other.
    func unmatched(in delimiters: [MarkdownDelimiter]) -> [MarkdownUnmatchedDelimiter] {
        delimiters.compactMap { delimiter in
            guard delimiter.canOpen || delimiter.canClose, delimiter.consumed < delimiter.length else {
                return nil
            }
            let left = delimiter.length - delimiter.consumed
            // An opener's matches use its inner (rightmost) characters, a closer's its leftmost.
            let isCloser = delimiter.canClose && !delimiter.canOpen
            let position = isCloser ? delimiter.start + delimiter.consumed : delimiter.start
            return MarkdownUnmatchedDelimiter(marker: String(repeating: Character(delimiter.character), count: left),
                                              line: lineOf[position],
                                              column: columnOf[position])
        }
    }
}
