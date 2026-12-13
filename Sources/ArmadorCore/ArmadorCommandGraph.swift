//
//  ArmadorCommandGraph.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The subcommands of armador and what each one runs or reuses — armador's half of the commands
/// graph, derived from its sources.
///
/// A shared, launching type becomes a flow node so its work is drawn once; a facet is reached only
/// from code that names its members, so each subcommand draws its own tools. See
/// `specs/build-and-commands.md` § Style, docs, housekeeping (the commands graph, *armador*).
public struct ArmadorCommandGraph: Sendable {
    /// Every subcommand that runs (not a group), by the type that declares it: `TestCommand` → `test`.
    public let subcommands: [String: String]
    /// The subcommands that only group others (`test-session`).
    public let groups: Set<String>
    /// The flows: shared, launching, non-command types.
    public let flows: Set<String>
    /// Edges from subcommands and flows to the subcommands, flows and tools they run or reuse.
    public let edges: Set<CommandGraphEdge>
    /// Why the derivation is incomplete; empty when the graph is whole.
    public let problems: [CommandsGraphError]

    /// Derive the graph from armador's source files.
    public init(files: [ArmadorSourceFile]) {
        let byOwner = Dictionary(grouping: files, by: \.owner)
        let owners = Set(byOwner.keys)
        let tree = ArmadorCommandTree(byOwner)
        subcommands = tree.subcommands
        groups = tree.groups
        var references: [String: Set<String>] = [:]
        for (owner, files) in byOwner {
            let names = files.reduce(into: Set<String>()) { $0.formUnion($1.identifiers) }
            references[owner] = names.intersection(owners).subtracting([owner])
        }
        let launches = Self.launches(files, byOwner: byOwner)
        problems = launches.problems
        let commandTypes = Set(tree.subcommands.keys)
        let passive = owners.subtracting(commandTypes).subtracting(tree.containers)
        let typeFiles = ArmadorTypeFiles(byOwner)
        let flows = Self.flows(passive: passive,
                               commands: commandTypes,
                               references: references,
                               files: typeFiles,
                               tools: launches.tools)
        self.flows = flows

        var nodes: [String: CommandGraphNode] = [:]
        for (type, name) in tree.subcommands {
            nodes[type] = .armador(name)
        }
        for type in flows {
            nodes[type] = .flow(type)
        }
        // A subcommand or flow reached on the way is an edge, not more tools: its own tools are drawn from it.
        // A subcommand starts from all its files; a flow from its core, so what a flow's facet launches is
        // drawn from each subcommand that names the facet's members, not from the flow every user shares.
        let followed = passive.subtracting(flows)
        var edges: Set<CommandGraphEdge> = []
        for (type, node) in nodes {
            let entering = commandTypes.contains(type) ? byOwner[type] ?? [] : typeFiles.core[type] ?? []
            let reached = typeFiles.reach(from: type, entering: entering, through: followed, open: flows)
            for target in reached.types where target != type {
                if let other = nodes[target] {
                    edges.insert(CommandGraphEdge(node, other))
                }
            }
            for file in reached.files {
                for tool in launches.tools[file] ?? [] {
                    edges.insert(CommandGraphEdge(node, .tool(tool)))
                }
            }
        }
        self.edges = edges
    }

    /// The graph of a prebuilt armador whose sources are absent: its subcommands and groups only, with
    /// no flows and no edges, because what a subcommand runs is read from sources. Each path names a
    /// runnable subcommand from the root down (`["build"]`, `["test-session", "start"]`); every proper
    /// prefix of a path is a group. A subcommand is keyed by its own full name, as no type is known.
    public init(subcommandPaths: [[String]]) {
        var subcommands: [String: String] = [:]
        var groups: Set<String> = []
        for path in subcommandPaths where !path.isEmpty {
            let full = path.joined(separator: " ")
            subcommands[full] = full
            for length in 1 ..< path.count {
                groups.insert(path.prefix(length).joined(separator: " "))
            }
        }
        self.subcommands = subcommands
        self.groups = groups
        flows = []
        edges = []
        problems = []
    }

    /// The tools each file launches (plumbing removed), by file name, and the launch problems.
    static func launches(_ files: [ArmadorSourceFile], byOwner: [String: [ArmadorSourceFile]])
        -> (tools: [String: Set<String>], problems: [CommandsGraphError]) {
        var tools: [String: Set<String>] = [:]
        var problems: [CommandsGraphError] = []
        var used: Set<String> = []
        var launchers: Set<String> = []
        for file in files.sorted(by: { $0.name < $1.name }) {
            if ArmadorLaunchScanner.launchesDirectly(file) {
                launchers.insert(file.name)
                if !ArmadorLaunchDeclarations.launcherImplementations.contains(file.name) {
                    problems.append(.undeclaredLauncher(file: file.name))
                }
            }
            let sites = ArmadorLaunchScanner.sites(in: file, lookup: byOwner)
            tools[file.name, default: []].formUnion(sites.tools)
            for expression in sites.unresolved {
                let key = "\(file.name): \(expression)"
                if let declared = ArmadorLaunchDeclarations.nonLiteralSites[key] {
                    used.insert(key)
                    tools[file.name, default: []].formUnion(declared)
                } else {
                    problems.append(.unresolvedLaunch(file: file.name, expression: expression))
                }
            }
        }
        for key in Set(ArmadorLaunchDeclarations.nonLiteralSites.keys).subtracting(used).sorted() {
            problems.append(.staleDeclaration(key))
        }
        for name in ArmadorLaunchDeclarations.launcherImplementations.subtracting(launchers).sorted() {
            problems.append(.staleDeclaration("launcherImplementations: \(name)"))
        }
        return (tools.mapValues { $0.subtracting(ArmadorLaunchDeclarations.plumbing) }, problems)
    }

    /// The passive types that two or more commands reference directly and whose core reaches a tool
    /// (`tools` is by file name). A type whose launches all sit in facets is no flow: which facet a
    /// command reaches depends on the members it names, so those tools are drawn per command.
    static func flows(passive: Set<String>,
                      commands: Set<String>,
                      references: [String: Set<String>],
                      files: ArmadorTypeFiles,
                      tools: [String: Set<String>]) -> Set<String> {
        passive.filter { type in
            let users = commands.filter { references[$0]?.contains(type) == true }
            guard users.count >= 2 else {
                return false
            }
            let reached = files.reach(from: type, entering: files.core[type] ?? [], through: passive)
            return reached.files.contains { !(tools[$0] ?? []).isEmpty }
        }
    }
}
