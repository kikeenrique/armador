//
//  ArmadorCommandTree.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// armador's subcommand tree as its sources declare it: every `CommandConfiguration(commandName:)`,
/// nested through the `subcommands: [...]` lists, so `TestSessionStartCommand` is `test-session start`.
struct ArmadorCommandTree {
    /// Every subcommand that runs (not a group), by declaring type.
    let subcommands: [String: String]
    /// The full names of the subcommands that only group others.
    let groups: Set<String>
    /// The types that are a group or the root command.
    let containers: Set<String>

    /// Read the tree from the package's files, grouped by owning type.
    init(_ byOwner: [String: [ArmadorSourceFile]]) {
        var names: [String: String] = [:]
        var children: [String: [String]] = [:]
        for (owner, files) in byOwner {
            for file in files {
                if let name = Self.literal(after: "commandName", in: file.tokens) {
                    names[owner] = name
                }
                let listed = Self.subcommandTypes(in: file.tokens)
                if !listed.isEmpty {
                    children[owner, default: []] += listed
                }
            }
        }
        let listedAnywhere = Set(children.values.joined())
        let roots = children.keys.filter { !listedAnywhere.contains($0) }
        var subcommands: [String: String] = [:]
        var groups: Set<String> = []
        var containers = Set(roots)
        var pending = roots.flatMap { root in (children[root] ?? []).map { (type: $0, prefix: "") } }
        while let next = pending.popLast() {
            guard let name = names[next.type] else {
                continue
            }
            let full = next.prefix + name
            if let nested = children[next.type], !nested.isEmpty {
                groups.insert(full)
                containers.insert(next.type)
                pending += nested.map { (type: $0, prefix: full + " ") }
            } else {
                subcommands[next.type] = full
            }
        }
        self.subcommands = subcommands
        self.groups = groups
        self.containers = containers
    }

    /// The string literal after `<label>:` in `tokens`.
    static func literal(after label: String, in tokens: [SwiftToken]) -> String? {
        for index in tokens.indices.dropLast(2)
            where tokens[index] == .identifier(label) && tokens[index + 1] == .punctuation(":") {
            return tokens[index + 2].literal
        }
        return nil
    }

    /// The `Type` names in a `subcommands: [Type.self, …]` list.
    static func subcommandTypes(in tokens: [SwiftToken]) -> [String] {
        guard let start = tokens.indices.dropLast(2).first(where: {
            tokens[$0] == .identifier("subcommands") && tokens[$0 + 1] == .punctuation(":")
                && tokens[$0 + 2] == .punctuation("[")
        }) else {
            return []
        }
        var types: [String] = []
        var index = start + 3
        while index + 2 < tokens.count, tokens[index] != .punctuation("]") {
            if let name = tokens[index].identifier, tokens[index + 1] == .punctuation("."),
               tokens[index + 2] == .identifier("self") {
                types.append(name)
            }
            index += 1
        }
        return types
    }
}
