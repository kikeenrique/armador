//
//  CommandGraphEdge.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One arrow of the commands graph: `from` runs, depends on or reuses `to`.
public struct CommandGraphEdge: Hashable, Comparable, Sendable, CustomStringConvertible {
    /// The command that runs.
    public let from: CommandGraphNode
    /// What it runs, depends on or reuses.
    public let to: CommandGraphNode

    /// `from → to`, for messages and test failures.
    public var description: String {
        "\(from) → \(to)"
    }

    /// An arrow from `from` to `to`.
    public init(_ from: CommandGraphNode, _ to: CommandGraphNode) {
        self.from = from
        self.to = to
    }

    /// Source first, then target, each in ``CommandGraphNode`` order.
    public static func < (lhs: CommandGraphEdge, rhs: CommandGraphEdge) -> Bool {
        lhs.from == rhs.from ? lhs.to < rhs.to : lhs.from < rhs.from
    }
}
