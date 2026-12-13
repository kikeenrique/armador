//
//  CommandsGraphDiagram.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One diagram of the commands graph: a group's tasks and everything they reach.
public struct CommandsGraphDiagram: Equatable, Sendable {
    /// The group's title.
    public let title: String
    /// The file name the diagram is written under, without extension.
    public let slug: String
    /// Every node drawn, sorted.
    public let nodes: [CommandGraphNode]
    /// Every edge drawn, sorted.
    public let edges: [CommandGraphEdge]

    /// The diagram as Mermaid source.
    public var mermaid: String {
        CommandGraphMermaid.render(title: title, nodes: nodes, edges: edges)
    }

    /// A diagram of `nodes` and `edges` (sorted here, so the output never depends on input order).
    public init(title: String, slug: String, nodes: [CommandGraphNode], edges: [CommandGraphEdge]) {
        self.title = title
        self.slug = slug
        self.nodes = nodes.sorted()
        self.edges = edges.sorted()
    }
}
