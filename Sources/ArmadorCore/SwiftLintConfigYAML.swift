//
//  SwiftLintConfigYAML.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The few YAML scalar rules `swiftlint-config-check` needs to read rule lists line by line: an inline
/// `#` comment (outside quotes, after whitespace) ends the value, a quoted scalar loses its quotes, and
/// a mapping, flow collection, boolean or null is not a rule identifier.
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

    /// Whether ``flowList(_:)`` can read `value`: a one-line `[a, "b"]` with no nested collection and no
    /// comma inside an entry's quotes.
    static func isFlowList(_ value: String) -> Bool {
        value.count >= 2 && value.hasPrefix("[") && value.hasSuffix("]")
            && !flowList(value).contains { $0.contains { "\"'[]{}".contains($0) } }
    }

    /// The entries of a one-line `[a, "b"]`, unquoted.
    static func flowList(_ value: String) -> [String] {
        value.dropFirst()
            .dropLast()
            .split(separator: ",")
            .map { unquotedScalarValue(String($0)) }
            .filter { !$0.isEmpty }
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
