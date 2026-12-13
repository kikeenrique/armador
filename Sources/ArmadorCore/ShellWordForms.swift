//
//  ShellWordForms.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The shapes of shell text the commands-graph lexer recognises without lexing: a `case` pattern and
/// an assignment word.
enum ShellWordForms {
    /// `line` without a leading `case` pattern (`--macos)`, `ios|visionos)`, `*)`), or unchanged when
    /// it does not start with one. A pattern holds no whitespace, `(` or `$`.
    static func removingCasePattern(_ line: String) -> String {
        let chars = Array(line)
        var start = chars.firstIndex { !$0.isWhitespace } ?? chars.count
        if start < chars.count, chars[start] == "(" {
            start += 1
        }
        var cursor = start
        while cursor < chars.count {
            let char = chars[cursor]
            if char == ")" {
                return cursor > start ? String(chars[(cursor + 1)...]) : line
            }
            if char.isWhitespace || char == "(" || char == "$" {
                return line
            }
            cursor += 1
        }
        return line
    }

    /// `(name, value)` when `word` is an assignment (`NAME=value`, `NAME+=value`, `NAME[k]=value`).
    static func assignment(_ word: String) -> (name: String, value: String)? {
        guard let equals = word.firstIndex(of: "=") else {
            return nil
        }
        var name = String(word[..<equals])
        if name.hasSuffix("+") {
            name.removeLast()
        }
        if let bracket = name.firstIndex(of: "["), name.hasSuffix("]") {
            name = String(name[..<bracket])
        }
        guard let first = name.first, first.isLetter || first == "_",
              name.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "_") }) else {
            return nil
        }
        return (name, String(word[word.index(after: equals)...]))
    }
}
