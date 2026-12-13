//
//  SwiftTokenizer.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Tokenizes Swift source for the commands graph's armador scan and `check-test-plans`' manifest rule:
/// identifiers, string literals and punctuation, with whitespace and comments (nested block comments
/// included) dropped.
///
/// String literals — plain, multi-line and raw — are read whole, so a `//` inside one is text, and an
/// interpolation's tokens follow its string token.
public struct SwiftTokenizer {
    private let chars: [Character]
    private var index: Int
    private var tokens: [SwiftToken] = []

    /// The tokens of `text`.
    public static func tokens(in text: String) -> [SwiftToken] {
        var tokenizer = SwiftTokenizer(chars: Array(text), index: 0)
        tokenizer.run(untilClosingParenthesis: false)
        return tokenizer.tokens
    }

    private func character(at offset: Int) -> Character? {
        index + offset < chars.count ? chars[index + offset] : nil
    }

    /// Tokenize to the end, or — inside an interpolation — to the `)` that closes it (consumed).
    private mutating func run(untilClosingParenthesis: Bool) {
        var depth = 0
        while index < chars.count {
            let char = chars[index]
            if char.isWhitespace {
                index += 1
            } else if char == "/", character(at: 1) == "/" {
                skipLineComment()
            } else if char == "/", character(at: 1) == "*" {
                skipBlockComment()
            } else if char == "\"" || (char == "#" && startsRawString()) {
                readString()
            } else if char.isLetter || char.isNumber || char == "_" || char == "`" {
                readIdentifier()
            } else {
                if untilClosingParenthesis, char == ")" {
                    if depth == 0 {
                        index += 1
                        return
                    }
                    depth -= 1
                } else if untilClosingParenthesis, char == "(" {
                    depth += 1
                }
                tokens.append(.punctuation(char))
                index += 1
            }
        }
    }

    private mutating func skipLineComment() {
        while index < chars.count, chars[index] != "\n" {
            index += 1
        }
    }

    private mutating func skipBlockComment() {
        var depth = 0
        while index < chars.count {
            if chars[index] == "/", character(at: 1) == "*" {
                depth += 1
                index += 2
            } else if chars[index] == "*", character(at: 1) == "/" {
                depth -= 1
                index += 2
                if depth == 0 {
                    return
                }
            } else {
                index += 1
            }
        }
    }

    /// Whether the `#` at `index` opens a raw string (`#"`, `##"`).
    private func startsRawString() -> Bool {
        var offset = 0
        while character(at: offset) == "#" {
            offset += 1
        }
        return character(at: offset) == "\""
    }

    private mutating func readIdentifier() {
        if chars[index] == "`" {
            index += 1
        }
        let start = index
        while index < chars.count, chars[index].isLetter || chars[index].isNumber || chars[index] == "_" {
            index += 1
        }
        tokens.append(.identifier(String(chars[start ..< index])))
        if index < chars.count, chars[index] == "`" {
            index += 1
        }
    }

    /// A string literal at `index`: its hashes, its quote (one or three), its text and interpolations.
    private mutating func readString() {
        var hashes = 0
        while chars[index] == "#" {
            hashes += 1
            index += 1
        }
        let quotes = character(at: 1) == "\"" && character(at: 2) == "\"" ? 3 : 1
        index += quotes
        var text = ""
        var interpolations: [SwiftToken] = []
        var interpolated = false
        while index < chars.count, !closesString(quotes: quotes, hashes: hashes) {
            if chars[index] == "\\", let escape = escapeLength(hashes: hashes) {
                if character(at: escape) == "(" {
                    var inner = SwiftTokenizer(chars: chars, index: index + escape + 1)
                    inner.run(untilClosingParenthesis: true)
                    interpolations += inner.tokens
                    index = inner.index
                    interpolated = true
                    continue
                }
                if let escaped = character(at: escape) {
                    text.append(escaped)
                }
                index += escape + 1
                continue
            }
            text.append(chars[index])
            index += 1
        }
        index = min(index + quotes + hashes, chars.count)
        tokens.append(.string(text, interpolated: interpolated))
        tokens += interpolations
    }

    /// The offset past a `\` and its hashes when they form an escape of a string with `hashes`
    /// hashes (`\` for a plain string, `\#` for `#"…"#`), or `nil` when the backslash is literal.
    private func escapeLength(hashes: Int) -> Int? {
        for offset in 0 ..< hashes where character(at: 1 + offset) != "#" {
            return nil
        }
        return 1 + hashes
    }

    /// Whether the string's closing delimiter starts at `index`.
    private func closesString(quotes: Int, hashes: Int) -> Bool {
        for offset in 0 ..< quotes where character(at: offset) != "\"" {
            return false
        }
        for offset in 0 ..< hashes where character(at: quotes + offset) != "#" {
            return false
        }
        return true
    }
}
