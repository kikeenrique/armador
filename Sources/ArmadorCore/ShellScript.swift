//
//  ShellScript.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  What a mise task shim runs, read from its text well enough to draw the commands graph — NOT a
//  shell parser. Comment lines, heredoc bodies, quoted text, `[[ … ]]` tests, arithmetic and case
//  patterns are set aside; what is left is split into simple commands at `|`, `||`, `&&`, `;`, `&`,
//  `{`, `}` and parentheses, and every `$(…)`, `<(…)` and `>(…)` becomes a command of its own.
//

/// The simple commands of a zsh/bash script, with the assignments and functions it defines.
public struct ShellScript: Equatable, Sendable {
    /// Every simple command in source order, as its words with the quotes removed. A command
    /// substitution is a command of its own; in the word that held it, it reads `$(@<index>)`, the
    /// index of that command in this array.
    public let commands: [[String]]
    /// `NAME=value` assignments: the last value assigned to each name, as written (quotes removed).
    public let assignments: [String: String]
    /// The names of the functions the script defines.
    public let functions: Set<String>

    /// Read `text` as a script.
    public init(text: String) {
        var lexer = ShellScriptLexer()
        for line in Self.logicalLines(text) {
            lexer.read(line)
        }
        commands = lexer.commands
        assignments = lexer.assignments
        functions = lexer.functions
    }

    /// The script's lines with comment lines and heredoc bodies dropped and `\`-continued lines
    /// joined. Internal so the tests can pin the line handling on its own.
    static func logicalLines(_ text: String) -> [String] {
        var lines: [String] = []
        var pending = ""
        var heredocEnd: String?
        for raw in text.components(separatedBy: "\n") {
            if let end = heredocEnd {
                if raw.trimmingCharacters(in: .whitespaces) == end {
                    heredocEnd = nil
                }
                continue
            }
            if pending.isEmpty, raw.trimmingCharacters(in: .whitespaces).hasPrefix("#") {
                continue
            }
            if raw.hasSuffix("\\") {
                pending += String(raw.dropLast()) + " "
                continue
            }
            let line = pending + raw
            pending = ""
            heredocEnd = heredocDelimiter(in: line)
            lines.append(line)
        }
        if !pending.isEmpty {
            lines.append(pending)
        }
        return lines
    }

    /// The word that ends a heredoc opened on `line` (`<<EOF`, `<<-'EOF'`, `<< "EOF"`), or `nil`.
    /// A here-string (`<<<`) opens none.
    static func heredocDelimiter(in line: String) -> String? {
        let chars = Array(line)
        var index = 0
        while index + 1 < chars.count {
            guard chars[index] == "<", chars[index + 1] == "<" else {
                index += 1
                continue
            }
            var cursor = index + 2
            if cursor < chars.count, chars[cursor] == "<" {
                index = cursor + 1
                continue
            }
            if cursor < chars.count, chars[cursor] == "-" {
                cursor += 1
            }
            while cursor < chars.count, chars[cursor] == " " {
                cursor += 1
            }
            let word = chars[cursor...].prefix { !$0.isWhitespace && $0 != ";" && $0 != "|" && $0 != "&" }
            let delimiter = String(word).replacingOccurrences(of: "'", with: "").replacingOccurrences(of: "\"", with: "")
            return delimiter.isEmpty ? nil : delimiter
        }
        return nil
    }
}
