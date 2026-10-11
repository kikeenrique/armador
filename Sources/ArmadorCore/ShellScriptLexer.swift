//
//  ShellScriptLexer.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The character-level half of `ShellScript`: one logical line at a time, into simple commands.
//  Internal; `ShellScript` is the public face and the tests drive it through that.
//

/// Splits logical shell lines into simple commands, recording assignments, functions and `case` depth.
struct ShellScriptLexer {
    /// Every simple command read so far, in source order (a substitution before the command holding it).
    private(set) var commands: [[String]] = []
    /// The last value assigned to each name.
    private(set) var assignments: [String: String] = [:]
    /// The functions defined so far.
    private(set) var functions: Set<String> = []
    /// How many `case … esac` blocks the next line is inside; their pattern lines lose the pattern.
    private var caseDepth = 0
    private var chars: [Character] = []
    private var index = 0

    /// Read one logical line (comments, heredoc bodies and continuations already handled).
    mutating func read(_ line: String) {
        chars = Array(caseDepth > 0 ? ShellWordForms.removingCasePattern(line) : line)
        index = 0
        lexCommands(until: nil)
    }

    /// Lex simple commands until `closer` (consumed) or the end of the line.
    private mutating func lexCommands(until closer: Character?) {
        var words: [String] = []
        var word = ""
        while index < chars.count {
            let char = chars[index]
            if let closer, char == closer {
                index += 1
                break
            }
            if !consumeWordCharacter(char, words: &words, word: &word) {
                consumeOperator(char, words: &words, word: &word)
            }
        }
        endCommand(&words, &word)
    }

    /// Quoting, expansions, whitespace and comments. Returns `false` for a character it leaves to
    /// ``consumeOperator(_:words:word:)``.
    private mutating func consumeWordCharacter(_ char: Character, words: inout [String], word: inout String) -> Bool {
        switch char {
        case "\\":
            index += 1
            if index < chars.count {
                word.append(chars[index])
            }
            index += 1
        case "'":
            word += readSingleQuoted()
        case "\"":
            word += readDoubleQuoted()
        case "$":
            word += readDollar()
        case " ",
             "\t":
            endWord(&words, &word)
            index += 1
        case "#" where word.isEmpty:
            index = chars.count
        default:
            return false
        }
        return true
    }

    /// Separators, parentheses, redirections, braces and `[[ … ]]`; anything else joins the word.
    private mutating func consumeOperator(_ char: Character, words: inout [String], word: inout String) {
        let next: Character? = index + 1 < chars.count ? chars[index + 1] : nil
        let opensSubstitution = word.isEmpty && next == "("
        let standsAlone = word.isEmpty && (next == nil || next == " " || next == ";")
        switch char {
        case "&" where word.hasSuffix(">") || word.hasSuffix("<") || next == ">":
            word.append(char)
            index += 1
        case "|",
             ";",
             "&":
            endCommand(&words, &word)
            while index < chars.count, "|;&".contains(chars[index]) {
                index += 1
            }
        case "(":
            openParenthesis(words: &words, word: &word)
        case ")":
            endCommand(&words, &word)
            index += 1
        case "<" where opensSubstitution,
             ">" where opensSubstitution:
            index += 2
            word = substitution()
        case "{" where standsAlone,
             "}" where standsAlone:
            endCommand(&words, &word)
            index += 1
        case "[" where word.isEmpty && next == "[":
            skipConditional()
        default:
            word.append(char)
            index += 1
        }
    }

    /// A `(`: part of the word after `=` or a glob (`=(…)`, `*(N)`, `name()`), an arithmetic command
    /// (`(( … ))`, dropped), or a subshell (a command boundary).
    private mutating func openParenthesis(words: inout [String], word: inout String) {
        if !word.isEmpty {
            word += readBalanced(open: "(", close: ")")
        } else if index + 1 < chars.count, chars[index + 1] == "(" {
            _ = readBalanced(open: "(", close: ")")
        } else {
            endCommand(&words, &word)
            index += 1
        }
    }

    /// Lex a substitution whose opener was just consumed; its commands are recorded first and the
    /// word that held it reads `$(@<index of its first command>)`.
    private mutating func substitution() -> String {
        let start = commands.count
        lexCommands(until: ")")
        return commands.count > start ? "$(@\(start))" : "$()"
    }

    /// `$(…)` (a substitution), `$((…))` (arithmetic, kept raw), `${…}` (kept raw) or a bare `$`.
    private mutating func readDollar() -> String {
        let next: Character? = index + 1 < chars.count ? chars[index + 1] : nil
        let afterNext: Character? = index + 2 < chars.count ? chars[index + 2] : nil
        switch (next, afterNext) {
        case ("(", "("):
            index += 1
            return "$" + readBalanced(open: "(", close: ")")
        case ("(", _):
            index += 2
            return substitution()
        case ("{", _):
            index += 1
            return "$" + readBalanced(open: "{", close: "}")
        default:
            index += 1
            return "$"
        }
    }

    /// The text between single quotes, verbatim.
    private mutating func readSingleQuoted() -> String {
        index += 1
        let start = index
        while index < chars.count, chars[index] != "'" {
            index += 1
        }
        let text = String(chars[start ..< min(index, chars.count)])
        index += 1
        return text
    }

    /// The text between double quotes, with escapes resolved and substitutions lexed as commands.
    private mutating func readDoubleQuoted() -> String {
        index += 1
        var text = ""
        while index < chars.count {
            let char = chars[index]
            if char == "\"" {
                index += 1
                break
            }
            if char == "\\", index + 1 < chars.count {
                text.append(chars[index + 1])
                index += 2
            } else if char == "$" {
                text += readDollar()
            } else {
                text.append(char)
                index += 1
            }
        }
        return text
    }

    /// The raw text from the opener at `index` to its matching closer, quotes skipped whole.
    private mutating func readBalanced(open: Character, close: Character) -> String {
        let start = index
        var depth = 0
        var quote: Character?
        while index < chars.count {
            let char = chars[index]
            index += 1
            if let current = quote {
                if char == current {
                    quote = nil
                }
            } else if char == "'" || char == "\"" {
                quote = char
            } else if char == open {
                depth += 1
            } else if char == close {
                depth -= 1
                if depth == 0 {
                    break
                }
            }
        }
        return String(chars[start ..< index])
    }

    /// Skip a `[[ … ]]` test whole: it runs nothing, and its `||` / `&&` are not command boundaries.
    private mutating func skipConditional() {
        index += 2
        while index + 1 < chars.count, !(chars[index] == "]" && chars[index + 1] == "]") {
            index += 1
        }
        index = min(index + 2, chars.count)
    }

    private func endWord(_ words: inout [String], _ word: inout String) {
        if !word.isEmpty {
            words.append(word)
            word = ""
        }
    }

    private mutating func endCommand(_ words: inout [String], _ word: inout String) {
        endWord(&words, &word)
        guard !words.isEmpty else {
            return
        }
        record(words)
        words = []
    }

    /// Keep `words` as a command and note what it defines: assignments, a function, a `case` block.
    private mutating func record(_ words: [String]) {
        commands.append(words)
        var rest = words[...]
        if let first = rest.first, ShellCommandWords.declarations.contains(first) {
            rest = rest.dropFirst().drop { $0.hasPrefix("-") }
        }
        for word in rest {
            guard let (name, value) = ShellWordForms.assignment(word) else {
                break
            }
            assignments[name] = value
        }
        guard let first = words.first else {
            return
        }
        if first == "case" {
            caseDepth += 1
        } else if first == "esac" {
            caseDepth = max(0, caseDepth - 1)
        } else if first == "function", words.count > 1 {
            functions.insert(words[1])
        } else if first.hasSuffix("()") {
            functions.insert(String(first.dropLast(2)))
        }
    }
}
