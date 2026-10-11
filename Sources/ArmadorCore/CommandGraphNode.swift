//
//  CommandGraphNode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One box of the commands graph (`armador commands-graph`): a mise task, an armador subcommand, an
//  internal armador flow that several subcommands share, a repository script, or an external tool.
//

/// One box of the commands graph: what kind of command it is, and its name.
public struct CommandGraphNode: Hashable, Comparable, Sendable, CustomStringConvertible {
    /// What a node stands for. The case order is the order the emitter declares nodes in.
    public enum Kind: Int, CaseIterable, Sendable {
        /// A `mise/tasks/<name>` file, run as `mise run <name>`.
        case task
        /// An `armador` subcommand, named as typed after `armador` (`test`, `test-session start`).
        case armador
        /// An armador type that two or more subcommands reuse and that runs tools of its own.
        case flow
        /// A file of the repository run by an interpreter, such as `scripts/<name>.swift`.
        case script
        /// An external program, named by its executable (`xcrun simctl` is `simctl`).
        case tool

        /// The prefix of a node's Mermaid identifier, and the name of its `classDef`.
        public var className: String {
            switch self {
            case .task:
                "task"
            case .armador:
                "armador"
            case .flow:
                "flow"
            case .script:
                "script"
            case .tool:
                "tool"
            }
        }
    }

    /// What the node stands for.
    public let kind: Kind
    /// The node's name: a task name, an armador subcommand path, a type name, a script path or an executable.
    public let name: String

    /// The text the diagram shows in the box.
    public var label: String {
        kind == .armador ? "armador \(name)" : name
    }

    /// A Mermaid node identifier: the kind's prefix plus the name with every character outside
    /// `[A-Za-z0-9]` replaced by `_`, so it is stable and safe to emit unquoted.
    public var identifier: String {
        let safe = name.map { $0.isASCII && ($0.isLetter || $0.isNumber) ? $0 : "_" }
        return "\(kind.className)_\(String(safe))"
    }

    /// `kind:name`, for messages and test failures.
    public var description: String {
        "\(kind.className):\(name)"
    }

    /// A node of `kind` named `name`.
    public init(kind: Kind, name: String) {
        self.kind = kind
        self.name = name
    }

    /// A mise task node.
    public static func task(_ name: String) -> CommandGraphNode {
        CommandGraphNode(kind: .task, name: name)
    }

    /// An armador subcommand node.
    public static func armador(_ name: String) -> CommandGraphNode {
        CommandGraphNode(kind: .armador, name: name)
    }

    /// An armador flow node.
    public static func flow(_ name: String) -> CommandGraphNode {
        CommandGraphNode(kind: .flow, name: name)
    }

    /// A script node.
    public static func script(_ name: String) -> CommandGraphNode {
        CommandGraphNode(kind: .script, name: name)
    }

    /// An external tool node.
    public static func tool(_ name: String) -> CommandGraphNode {
        CommandGraphNode(kind: .tool, name: name)
    }

    /// Kind first (in case order), then name — the one order every listing uses, so output is stable.
    public static func < (lhs: CommandGraphNode, rhs: CommandGraphNode) -> Bool {
        lhs.kind == rhs.kind ? lhs.name < rhs.name : lhs.kind.rawValue < rhs.kind.rawValue
    }
}
