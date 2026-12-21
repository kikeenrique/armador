//
//  TestKindManifest+Arguments.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension TestKindManifest {
    /// The parenthesis and bracket depth of Swift source read one character at a time.
    ///
    /// The inside of a plain double-quoted string literal, backslash escapes included, is not structure: a
    /// version written as `"17.0, later"` or `"17.0)"` neither splits an argument list nor closes one.
    struct Nesting {
        /// How many parentheses and brackets are open.
        private(set) var depth = 0
        private var inString = false
        private var escaped = false

        /// Takes the next character; `true` when it is structure, outside a string literal and not its quote.
        mutating func read(_ character: Character) -> Bool {
            if inString {
                if escaped {
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "\"" {
                    inString = false
                }
                return false
            }
            switch character {
            case "\"":
                inString = true
                return false
            case "(",
                 "[":
                depth += 1
            case ")",
                 "]":
                depth -= 1
            default:
                break
            }
            return true
        }
    }

    /// The text between the parenthesis at `open` and its match.
    static func argumentList(in text: String, from open: String.Index) -> Substring {
        var nesting = Nesting()
        var index = open
        while index < text.endIndex {
            let character = text[index]
            if nesting.read(character), character == ")" || character == "]", nesting.depth == 0 {
                return text[text.index(after: open) ..< index]
            }
            index = text.index(after: index)
        }
        return text[text.index(after: open)...]
    }

    /// `label: expression` pairs split at the top-level commas of an argument list.
    static func arguments(of list: Substring) -> [String: String] {
        var parts: [String] = []
        var nesting = Nesting()
        var current = ""
        for character in list {
            if nesting.read(character), character == ",", nesting.depth == 0 {
                parts.append(current)
                current = ""
                continue
            }
            current.append(character)
        }
        parts.append(current)
        var result: [String: String] = [:]
        for part in parts {
            guard let colon = part.firstIndex(of: ":") else {
                continue
            }
            let label = part[..<colon].trimmingCharacters(in: .whitespacesAndNewlines)
            result[label] = part[part.index(after: colon)...].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return result
    }
}
