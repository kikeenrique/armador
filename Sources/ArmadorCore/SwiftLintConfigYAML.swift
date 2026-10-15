//
//  SwiftLintConfigYAML.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The few YAML scalar rules `swiftlint-config-check` needs to read `.swiftlint.yml`'s rule lists line
//  by line: an inline `#` comment (outside quotes, after whitespace) ends the value, a quoted scalar
//  loses its quotes, and a value that is a mapping, a flow collection, a boolean or null is not a rule
//  identifier string.
//

import Foundation

/// Line-level YAML scalar helpers.
enum SwiftLintConfigYAML {
    static func trim(_ string: String) -> String {
        string.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func leadingSpaceCount(_ line: String) -> Int {
        line.prefix { $0 == " " }.count
    }

    static func removeInlineComment(from scalar: String) -> String {
        var result = ""
        var inSingleQuote = false
        var inDoubleQuote = false
        var previous: Character?

        for character in scalar {
            if character == "'", !inDoubleQuote {
                inSingleQuote.toggle()
            } else if character == "\"", !inSingleQuote, previous != "\\" {
                inDoubleQuote.toggle()
            } else if character == "#", !inSingleQuote, !inDoubleQuote, previous == nil || previous == " " || previous == "\t" {
                break
            }
            result.append(character)
            previous = character
        }
        return trim(result)
    }

    static func unquotedScalarValue(_ scalar: String) -> String {
        let value = removeInlineComment(from: scalar)
        guard value.count >= 2 else {
            return value
        }
        if value.first == "\"", value.last == "\"" {
            return String(value.dropFirst().dropLast())
        }
        if value.first == "'", value.last == "'" {
            return String(value.dropFirst().dropLast())
        }
        return value
    }

    static func isStringScalar(_ scalar: String) -> Bool {
        let value = removeInlineComment(from: scalar)
        guard !value.isEmpty else {
            return true
        }
        if value.first == "\"" || value.first == "'" {
            return true
        }
        if value.contains(":") || value.first == "[" || value.first == "{" {
            return false
        }
        return !["true", "false", "null", "~"].contains(value.lowercased())
    }
}
