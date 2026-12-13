//
//  RoadmapHeadline.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Headline extraction and the column-bounded truncation every roadmap line uses.
///
/// A headline is an open item's leading bold text. Boards wrap a long bold span by closing it at the
/// line's end and reopening it on the next line, because Xcode's preview breaks a span left open
/// before an indented line, so such a pair is one headline; a span left open continues too. With no
/// leading bold span the first line's text is used.
public enum RoadmapHeadline {
    /// The widest line `armador roadmap` prints for an item, in characters.
    public static let lineWidth = 130

    /// The headline of an item whose first line's text (after checkbox and tag) is `first`, with
    /// `following` the board's next lines.
    public static func extract(first: Substring, following: ArraySlice<Substring>) -> String {
        let opening = first.trimmingCharacters(in: .whitespaces)
        guard opening.hasPrefix("**") else {
            return strip(opening)
        }
        var pieces: [String] = []
        var text = Substring(opening.dropFirst(2))
        var next = following.startIndex
        while true {
            if let close = text.range(of: "**") {
                pieces.append(String(text[..<close.lowerBound]))
                let after = text[close.upperBound...].trimmingCharacters(in: .whitespaces)
                guard after.isEmpty,
                      next < following.endIndex,
                      let continuation = continuation(following[next]),
                      continuation.hasPrefix("**") else {
                    break
                }
                text = Substring(continuation.dropFirst(2))
                next += 1
            } else {
                pieces.append(String(text))
                guard next < following.endIndex, let continuation = continuation(following[next]) else {
                    break
                }
                text = Substring(continuation)
                next += 1
            }
        }
        return strip(pieces.joined(separator: " "))
    }

    /// `text` cut to `width` characters, its last one replaced by `…` when it was longer.
    public static func truncate(_ text: String, to width: Int) -> String {
        guard text.count > width else {
            return text
        }
        guard width > 0 else {
            return ""
        }
        return String(text.prefix(width - 1)) + "…"
    }

    /// A line that continues an item's text: trimmed, or `nil` when it is blank, a heading, or a new
    /// list item.
    static func continuation(_ line: Substring) -> String? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        if trimmed.isEmpty || trimmed.hasPrefix("#") || trimmed.hasPrefix("- ") || trimmed.hasPrefix("* ") {
            return nil
        }
        return trimmed
    }

    /// `text` with links reduced to their text, backticks and emphasis asterisks removed, and runs of
    /// whitespace collapsed to one space. Inside a code span every character is kept as written — a
    /// `*` there is part of the literal (`scripts/*.swift`), not emphasis — and only its backticks go.
    static func strip(_ text: String) -> String {
        var output = ""
        var inCode = false
        var index = text.startIndex
        while index < text.endIndex {
            let character = text[index]
            if character == "`" {
                inCode.toggle()
                index = text.index(after: index)
                continue
            }
            if inCode {
                output.append(character)
                index = text.index(after: index)
                continue
            }
            if character == "[", let link = linkText(in: text, at: index) {
                output += link.text
                index = link.end
                continue
            }
            if character != "*" {
                output.append(character)
            }
            index = text.index(after: index)
        }
        return output.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }

    /// The text of a `[text](destination)` link opening at `start`, and the index after it.
    private static func linkText(in text: String, at start: String.Index) -> (text: String, end: String.Index)? {
        let afterBracket = text.index(after: start)
        guard let closeBracket = text[afterBracket...].firstIndex(of: "]") else {
            return nil
        }
        let openParen = text.index(after: closeBracket)
        guard openParen < text.endIndex, text[openParen] == "(",
              let closeParen = text[openParen...].firstIndex(of: ")") else {
            return nil
        }
        return (String(text[afterBracket ..< closeBracket]), text.index(after: closeParen))
    }
}
