//
//  MiseTaskScanner.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Reads a mise task file into a `MiseTaskShim`: its `#MISE` headers, and — for a shell script — the
//  program each simple command runs (`ShellScript`). `armador <sub>` becomes an armador node,
//  `mise run <task>` and `#MISE depends` a task node, `swift <path>.swift` a script node, `xcrun <tool>`
//  the tool it dispatches to, and any other program not in `ShellCommandWords.ignored` a tool node. A
//  command run through a variable (`"$DOCC" merge`) is resolved from the variable's assignment.
//

/// Scans mise task files.
public enum MiseTaskScanner {
    /// The interpreters whose body the scanner reads.
    public static let shells: Set<String> = ["sh", "bash", "zsh"]

    /// Scan the task `name` from its file's `text`. `armadorGroups` names the armador subcommands
    /// that only group others (`test-session`), so `armador test-session start` reads as one node.
    public static func scan(name: String, text: String, armadorGroups: Set<String>) -> MiseTaskShim {
        let lines = text.components(separatedBy: "\n")
        let interpreter = interpreter(ofShebang: lines.first ?? "")
        var invocations = Set(depends(in: lines).map(CommandGraphNode.task))
        let scanned = shells.contains(interpreter)
        if scanned {
            let script = ShellScript(text: text)
            for command in script.commands {
                if let node = node(for: command, in: script, armadorGroups: armadorGroups, depth: 0) {
                    invocations.insert(node)
                }
            }
        }
        return MiseTaskShim(name: name,
                            description: header("description", in: lines),
                            interpreter: interpreter,
                            scanned: scanned,
                            invocations: invocations.sorted())
    }

    /// The program a shebang line names (`#!/usr/bin/env zsh` → `zsh`), or `sh` with none.
    static func interpreter(ofShebang line: String) -> String {
        guard line.hasPrefix("#!") else {
            return "sh"
        }
        let words = line.dropFirst(2).split(separator: " ").map(String.init)
        guard let first = words.first else {
            return "sh"
        }
        if lastPathComponent(first) == "env" {
            return words.dropFirst().first { !$0.hasPrefix("-") }.map(lastPathComponent) ?? "sh"
        }
        return lastPathComponent(first)
    }

    /// The value of a `#MISE <key>=` header, without surrounding quotes.
    static func header(_ key: String, in lines: [String]) -> String? {
        let prefix = "#MISE \(key)="
        guard let line = lines.first(where: { $0.hasPrefix(prefix) }) else {
            return nil
        }
        var value = String(line.dropFirst(prefix.count)).trimmingCharacters(in: .whitespaces)
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            value = String(value.dropFirst().dropLast())
        }
        return value
    }

    /// The task names in a `#MISE depends=[…]` (or `depends="…"`) header.
    static func depends(in lines: [String]) -> [String] {
        guard let value = header("depends", in: lines) else {
            return []
        }
        let parts = value.components(separatedBy: "\"")
        guard parts.count > 1 else {
            return value.isEmpty ? [] : [value]
        }
        // The quoted names are the odd parts: `["a", "b"]` splits into `[`, `a`, `, `, `b`, `]`.
        return stride(from: 1, to: parts.count, by: 2).map { parts[$0] }.filter { !$0.isEmpty }
    }

    /// The node one simple command runs, or `nil` for plumbing, a function or an unresolvable word.
    static func node(for words: [String], in script: ShellScript, armadorGroups: Set<String>, depth: Int) -> CommandGraphNode? {
        let rest = commandWords(words)
        guard var program = rest.first, depth < 4, !program.hasPrefix("$(@") else {
            return nil
        }
        if program.hasPrefix("$") {
            guard let value = script.assignments[variableName(program)] else {
                return nil
            }
            if let index = substitutionIndex(value), index < script.commands.count {
                return node(for: script.commands[index], in: script, armadorGroups: armadorGroups, depth: depth + 1)
            }
            program = value
        }
        program = lastPathComponent(program)
        guard !program.isEmpty, !program.contains("$"), !program.hasSuffix("()"), !script.functions.contains(program),
              !ShellCommandWords.ignored.contains(program) else {
            return nil
        }
        return node(program: program, arguments: Array(rest.dropFirst()), armadorGroups: armadorGroups)
    }

    /// The node for `program` run with `arguments`.
    static func node(program: String, arguments: [String], armadorGroups: Set<String>) -> CommandGraphNode {
        let operands = arguments.filter { !$0.hasPrefix("-") && !isRedirection($0) }
        switch program {
        case "armador":
            guard let subcommand = operands.first else {
                return .tool(program)
            }
            if armadorGroups.contains(subcommand), operands.count > 1 {
                return .armador("\(subcommand) \(operands[1])")
            }
            return .armador(subcommand)
        case "mise":
            return operands.first == "run" && operands.count > 1 ? .task(operands[1]) : .tool(program)
        case "swift":
            if let path = operands.first, path.hasSuffix(".swift") {
                return .script(path)
            }
            return .tool(program)
        default:
            if ArmadorLaunchDeclarations.dispatchers.contains(program), let tool = operands.first {
                return .tool(lastPathComponent(tool))
            }
            return .tool(program)
        }
    }

    /// `words` without the leading assignments, redirections and prefix keywords (`if`, `!`, `exec`).
    static func commandWords(_ words: [String]) -> ArraySlice<String> {
        var rest = words[...]
        while let first = rest.first {
            if ShellCommandWords.prefixes.contains(first) || ShellWordForms.assignment(first) != nil {
                rest = rest.dropFirst()
            } else if isRedirection(first) {
                rest = rest.dropFirst(first.allSatisfy { "0123456789&<>".contains($0) } ? 2 : 1)
            } else {
                break
            }
        }
        return rest
    }

    /// Whether `word` is a redirection (`>`, `2>&1`, `>/dev/null`, `<file`).
    static func isRedirection(_ word: String) -> Bool {
        let operatorStart = word.drop { $0.isNumber || $0 == "&" }
        return operatorStart.first == ">" || operatorStart.first == "<"
    }

    /// The variable a `$NAME`, `${NAME}` or `${NAME:-default}` word reads.
    static func variableName(_ word: String) -> String {
        word.drop { $0 == "$" || $0 == "{" }.prefix { $0.isLetter || $0.isNumber || $0 == "_" }.description
    }

    /// The command index in a `$(@<index>)` value, or `nil` for any other value.
    static func substitutionIndex(_ value: String) -> Int? {
        guard value.hasPrefix("$(@"), let close = value.firstIndex(of: ")") else {
            return nil
        }
        return Int(value[value.index(value.startIndex, offsetBy: 3) ..< close])
    }

    /// The last `/`-separated component of `path`.
    static func lastPathComponent(_ path: String) -> String {
        path.split(separator: "/").last.map(String.init) ?? path
    }
}
