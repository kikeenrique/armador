//
//  MarkdownLine.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What one source line is, read on its own: the block-level tests ``MarkdownBlockScanner`` and
/// ``MarkdownListShapeScanner`` apply.
enum MarkdownLine {
    static func strippingBlockQuote(_ line: Substring) -> Substring {
        var rest = line
        while true {
            let afterIndent = rest.drop { $0 == " " }
            guard rest.count - afterIndent.count <= 3, afterIndent.first == ">" else {
                return rest
            }
            rest = afterIndent.dropFirst()
            if rest.first == " " {
                rest = rest.dropFirst()
            }
        }
    }

    static func indentWidth(_ line: Substring) -> Int {
        var width = 0
        for character in line {
            if character == " " {
                width += 1
            } else if character == "\t" {
                width += 4 - width % 4
            } else {
                break
            }
        }
        return width
    }

    static func openingFence(_ trimmed: Substring) -> MarkdownFence? {
        guard let character = trimmed.first, character == "`" || character == "~" else {
            return nil
        }
        let length = trimmed.prefix { $0 == character }.count
        guard length >= 3 else {
            return nil
        }
        if character == "`", trimmed.dropFirst(length).contains("`") {
            return nil
        }
        return MarkdownFence(character: character, length: length)
    }

    static func closes(_ fence: MarkdownFence, _ trimmed: Substring) -> Bool {
        let length = trimmed.prefix { $0 == fence.character }.count
        return length >= fence.length && trimmed.dropFirst(length).allSatisfy(\.isWhitespace)
    }

    static func startsHTMLBlock(_ trimmed: Substring) -> Bool {
        guard trimmed.first == "<", let next = trimmed.dropFirst().first else {
            return false
        }
        return next.isLetter || next == "/"
    }

    /// A wrapped prose line's lead that starts a list: `+ ` (every renderer) or `0. ` / `0) `.
    static func unintendedMarker(_ trimmed: Substring) -> String? {
        if trimmed.hasPrefix("+ ") {
            return "+ "
        }
        if trimmed.hasPrefix("0. ") || trimmed.hasPrefix("0) ") {
            return String(trimmed.prefix(3))
        }
        return nil
    }

    static func isHeading(_ trimmed: Substring) -> Bool {
        let hashes = trimmed.prefix { $0 == "#" }.count
        guard (1 ... 6).contains(hashes) else {
            return false
        }
        let rest = trimmed.dropFirst(hashes)
        return rest.isEmpty || rest.first == " " || rest.first == "\t"
    }

    /// A thematic break, or a setext underline (which ends the paragraph above it).
    static func isBreak(_ trimmed: Substring) -> Bool {
        let marks = trimmed.filter { $0 != " " && $0 != "\t" }
        guard let mark = marks.first, ["-", "*", "_", "="].contains(mark) else {
            return false
        }
        return marks.allSatisfy { $0 == mark } && (marks.count >= 3 || mark == "=")
    }

    static func isLinkDefinition(_ trimmed: Substring) -> Bool {
        guard trimmed.first == "[", let close = trimmed.firstIndex(of: "]") else {
            return false
        }
        return trimmed[trimmed.index(after: close)...].first == ":"
    }

    static func listItem(_ content: Substring) -> MarkdownListItem? {
        let markerIndent = indentWidth(content)
        let marker = content.drop { $0 == " " || $0 == "\t" }
        var afterMarker: Substring
        var isOrdered = false
        var number = 0
        if let first = marker.first, first == "-" || first == "*" || first == "+" {
            afterMarker = marker.dropFirst()
        } else {
            let digits = marker.prefix { $0.isASCII && $0.isNumber }
            guard (1 ... 9).contains(digits.count),
                  let delimiter = marker.dropFirst(digits.count).first,
                  delimiter == "." || delimiter == ")" else {
                return nil
            }
            isOrdered = true
            number = Int(digits) ?? 0
            afterMarker = marker.dropFirst(digits.count + 1)
        }
        let markerWidth = marker.count - afterMarker.count
        if afterMarker.isEmpty {
            return MarkdownListItem(markerIndent: markerIndent,
                                    contentIndent: markerIndent + markerWidth + 1,
                                    isOrdered: isOrdered,
                                    number: number,
                                    content: afterMarker)
        }
        let spaces = afterMarker.prefix { $0 == " " }.count
        guard spaces > 0 else {
            return nil
        }
        afterMarker = afterMarker.dropFirst(spaces)
        return MarkdownListItem(markerIndent: markerIndent,
                                contentIndent: markerIndent + markerWidth + (spaces > 4 ? 1 : spaces),
                                isOrdered: isOrdered,
                                number: number,
                                content: afterMarker)
    }
}
