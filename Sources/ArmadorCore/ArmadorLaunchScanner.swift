//
//  ArmadorLaunchScanner.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Finds where an armador source file launches a program, and which program. A launch site is
//    · `Shell.run(<program>, <argv>, …)` and `Shell.pipe(<program>, <argv>, into: <program>, <argv>, …)`;
//    · a call of a declared argv launcher (`timeoutRun(["git", …], …)`);
//    · a `Step(executable: "<program>", arguments: [...])`-shaped declaration (a labelled
//      `executable:` holding a string literal), which a command runs later.
//  The program is read from a string literal, or a local `let` holding one. For a dispatcher
//  (`xcrun`) the drawn tool is the argv's first element that is not an option (`--find docc` is
//  `docc`): an array literal, a local `let` holding one, or the first array literal in the body of
//  the `Type.member(…)` function that builds it.
//  Anything else is reported unresolved, for `ArmadorLaunchDeclarations.nonLiteralSites` to name.
//

/// Reads launch sites out of armador source files.
public enum ArmadorLaunchScanner {
    /// The launch sites of `file`. `lookup` maps a type to its files, to read argv builders in other types.
    public static func sites(in file: ArmadorSourceFile, lookup: [String: [ArmadorSourceFile]]) -> ArmadorLaunchSites {
        var sites = ArmadorLaunchSites()
        for index in file.tokens.indices {
            for launch in launches(at: index, in: file.tokens) {
                record(program: launch.program, argv: launch.argv, file: file, lookup: lookup, into: &sites)
            }
        }
        return sites
    }

    /// Whether `file` starts a program itself rather than through `Shell`: a Foundation `Process()`,
    /// swift-subprocess's `Subprocess.run(`, or its unqualified `run(.name(…` / `run(.path(…` form.
    public static func launchesDirectly(_ file: ArmadorSourceFile) -> Bool {
        let tokens = file.tokens
        return tokens.indices.contains { index in
            startsFoundationProcess(at: index, in: tokens) || startsSubprocess(at: index, in: tokens)
        }
    }

    /// `Process()` at `index`.
    static func startsFoundationProcess(at index: Int, in tokens: [SwiftToken]) -> Bool {
        index + 2 < tokens.count && tokens[index] == .identifier("Process")
            && tokens[index + 1] == .punctuation("(") && tokens[index + 2] == .punctuation(")")
    }

    /// `Subprocess.run(` at `index`, or a bare `run(.name(` / `run(.path(` — swift-subprocess's
    /// executable spellings — that is not a member of something else.
    static func startsSubprocess(at index: Int, in tokens: [SwiftToken]) -> Bool {
        if index + 3 < tokens.count, tokens[index] == .identifier("Subprocess"), tokens[index + 1] == .punctuation("."),
           tokens[index + 2] == .identifier("run"), tokens[index + 3] == .punctuation("(") {
            return true
        }
        guard index + 4 < tokens.count, tokens[index] == .identifier("run"), tokens[index + 1] == .punctuation("("),
              tokens[index + 2] == .punctuation("."), tokens[index + 4] == .punctuation("("),
              tokens[index + 3] == .identifier("name") || tokens[index + 3] == .identifier("path") else {
            return false
        }
        return index == 0 || tokens[index - 1] != .punctuation(".")
    }

    /// The launches starting at `index`, as (program expression, argv expression) pairs.
    static func launches(at index: Int, in tokens: [SwiftToken]) -> [(program: [SwiftToken], argv: [SwiftToken])] {
        if let method = shellMethod(at: index, in: tokens) {
            let arguments = arguments(openingAt: index + 3, in: tokens)
            guard let first = arguments.first else {
                return []
            }
            var found = [(program: first.tokens, argv: unlabeled(arguments, at: 1))]
            if method == "pipe", let into = arguments.firstIndex(where: { $0.label == "into" }) {
                found.append((program: arguments[into].tokens, argv: unlabeled(arguments, at: into + 1)))
            }
            return found
        }
        if isArgvLauncherCall(at: index, in: tokens) {
            let elements = arrayElements(arguments(openingAt: index + 1, in: tokens).first?.tokens ?? [])
            guard let program = elements.first else {
                return []
            }
            let argv = elements.count > 1 ? [.punctuation("[")] + elements[1] + [.punctuation("]")] : []
            return [(program: program, argv: argv)]
        }
        if tokens[index] == .identifier("executable"), index + 2 < tokens.count, tokens[index + 1] == .punctuation(":"),
           tokens[index + 2].literal != nil {
            return [(program: [tokens[index + 2]], argv: labeledArgument("arguments", from: index + 3, in: tokens))]
        }
        return []
    }

    /// `run` or `pipe` when `Shell.run(` / `Shell.pipe(` starts at `index`.
    static func shellMethod(at index: Int, in tokens: [SwiftToken]) -> String? {
        guard index + 3 < tokens.count, tokens[index] == .identifier("Shell"), tokens[index + 1] == .punctuation("."),
              let method = tokens[index + 2].identifier, method == "run" || method == "pipe",
              tokens[index + 3] == .punctuation("(") else {
            return nil
        }
        return method
    }

    /// Whether a declared argv launcher is CALLED at `index` (not declared: no `func` before it).
    static func isArgvLauncherCall(at index: Int, in tokens: [SwiftToken]) -> Bool {
        guard let name = tokens[index].identifier, ArmadorLaunchDeclarations.argvLaunchers.contains(name),
              index + 1 < tokens.count, tokens[index + 1] == .punctuation("(") else {
            return false
        }
        return index == 0 || tokens[index - 1] != .identifier("func")
    }

    /// The arguments of the call whose `(` is at `open`, split at top-level commas, labels separated.
    static func arguments(openingAt open: Int, in tokens: [SwiftToken]) -> [(label: String?, tokens: [SwiftToken])] {
        var found: [(label: String?, tokens: [SwiftToken])] = []
        var current: [SwiftToken] = []
        var depth = 0
        var index = open + 1
        while index < tokens.count {
            let token = tokens[index]
            index += 1
            if case let .punctuation(char) = token {
                if "([{".contains(char) {
                    depth += 1
                } else if ")]}".contains(char) {
                    if depth == 0 {
                        break
                    }
                    depth -= 1
                } else if char == ",", depth == 0 {
                    found.append(labeled(current))
                    current = []
                    continue
                }
            }
            current.append(token)
        }
        if !current.isEmpty {
            found.append(labeled(current))
        }
        return found
    }

    /// The elements of an array literal's tokens, or none when `tokens` is not one.
    static func arrayElements(_ tokens: [SwiftToken]) -> [[SwiftToken]] {
        guard tokens.first == .punctuation("[") else {
            return []
        }
        return arguments(openingAt: 0, in: tokens).map(\.tokens)
    }

    /// The tokens of the argument labelled `label` in the call that encloses `start`.
    static func labeledArgument(_ label: String, from start: Int, in tokens: [SwiftToken]) -> [SwiftToken] {
        var depth = 0
        var index = start
        while index + 1 < tokens.count {
            if case let .punctuation(char) = tokens[index] {
                if "([{".contains(char) {
                    depth += 1
                } else if ")]}".contains(char) {
                    depth -= 1
                    if depth < 0 {
                        return []
                    }
                }
            }
            if depth == 0, tokens[index] == .identifier(label), tokens[index + 1] == .punctuation(":") {
                // `arguments(openingAt:)` starts one token after its opener, so the `:` stands in for one.
                return arguments(openingAt: index + 1, in: tokens).first.map(\.tokens) ?? []
            }
            index += 1
        }
        return []
    }

    /// Resolve a launch and add its tool, or its expression as unresolved.
    static func record(program: [SwiftToken],
                       argv: [SwiftToken],
                       file: ArmadorSourceFile,
                       lookup: [String: [ArmadorSourceFile]],
                       into sites: inout ArmadorLaunchSites) {
        guard let executable = constant(program, in: file.tokens) else {
            sites.unresolved.append(expression(program))
            return
        }
        guard ArmadorLaunchDeclarations.dispatchers.contains(executable) else {
            sites.tools.insert(MiseTaskScanner.lastPathComponent(executable))
            return
        }
        if let tool = firstArgument(argv, in: file, lookup: lookup) {
            sites.tools.insert(tool)
        } else {
            sites.unresolved.append(expression(argv))
        }
    }

    /// A string literal, or a `let`/`var` initialised with one.
    static func constant(_ tokens: [SwiftToken], in fileTokens: [SwiftToken]) -> String? {
        guard tokens.count == 1 else {
            return nil
        }
        if let literal = tokens[0].literal {
            return literal
        }
        guard let name = tokens[0].identifier else {
            return nil
        }
        return initialValue(of: name, in: fileTokens)?.first?.literal
    }

    /// The first element of an argv expression, when it is a literal the scanner can read.
    static func firstArgument(_ argv: [SwiftToken],
                              in file: ArmadorSourceFile,
                              lookup: [String: [ArmadorSourceFile]]) -> String? {
        if argv.first == .punctuation("["), argv.count > 1 {
            return firstTool(inArrayElements: argv.dropFirst())
        }
        if argv.count == 1, let name = argv[0].identifier, let value = initialValue(of: name, in: file.tokens),
           value.first == .punctuation("[") {
            return firstTool(inArrayElements: value.dropFirst())
        }
        guard argv.count >= 4, let type = argv[0].identifier, argv[1] == .punctuation("."),
              let member = argv[2].identifier, argv[3] == .punctuation("(") else {
            return nil
        }
        return (lookup[type] ?? []).lazy.compactMap { firstArrayLiteral(inFunction: member, in: $0.tokens) }.first
    }

    /// The first element of an array literal's elements (the tokens after its `[`) that is not an
    /// option: a dispatcher's own leading options are skipped (`xcrun --find docc` runs `docc`'s
    /// lookup). `nil` when an element before the tool is not a string literal.
    static func firstTool(inArrayElements tokens: ArraySlice<SwiftToken>) -> String? {
        for token in tokens {
            if token == .punctuation("]") {
                return nil
            }
            if token == .punctuation(",") {
                continue
            }
            guard let literal = token.literal else {
                return nil
            }
            if !literal.hasPrefix("-") {
                return literal
            }
        }
        return nil
    }

    /// The tokens after `=` in the first `let <name>` / `var <name>` declaration.
    static func initialValue(of name: String, in tokens: [SwiftToken]) -> ArraySlice<SwiftToken>? {
        for index in tokens.indices.dropLast(2) {
            guard tokens[index] == .identifier("let") || tokens[index] == .identifier("var"),
                  tokens[index + 1] == .identifier(name) else {
                continue
            }
            guard let equals = tokens[(index + 2)...].prefix(8).firstIndex(of: .punctuation("=")) else {
                return nil
            }
            return tokens[(equals + 1)...]
        }
        return nil
    }

    /// The first element of the first array literal in the body of `func <member>`.
    static func firstArrayLiteral(inFunction member: String, in tokens: [SwiftToken]) -> String? {
        guard let start = tokens.indices.dropLast().first(where: {
            tokens[$0] == .identifier("func") && tokens[$0 + 1] == .identifier(member)
        }) else {
            return nil
        }
        var index = start + 2
        while index + 1 < tokens.count, tokens[index] != .identifier("func") {
            if tokens[index] == .punctuation("["), let literal = tokens[index + 1].literal {
                return literal
            }
            index += 1
        }
        return nil
    }

    /// Source-like text of an expression, for a message or a ``ArmadorLaunchDeclarations/nonLiteralSites`` key.
    static func expression(_ tokens: [SwiftToken]) -> String {
        var text = ""
        var previousWasIdentifier = false
        for token in tokens {
            let isIdentifier = token.identifier != nil
            if isIdentifier, previousWasIdentifier {
                text += " "
            }
            text += token.text
            previousWasIdentifier = isIdentifier
        }
        return text
    }

    private static func unlabeled(_ arguments: [(label: String?, tokens: [SwiftToken])], at position: Int) -> [SwiftToken] {
        position < arguments.count && arguments[position].label == nil ? arguments[position].tokens : []
    }

    private static func labeled(_ tokens: [SwiftToken]) -> (label: String?, tokens: [SwiftToken]) {
        if tokens.count > 2, let label = tokens[0].identifier, tokens[1] == .punctuation(":") {
            return (label, Array(tokens.dropFirst(2)))
        }
        return (nil, tokens)
    }
}
