//
//  ArmadorCommandGraph.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  armador's half of the commands graph, derived from its sources:
//    · the subcommands — every `CommandConfiguration(commandName:)`, nested through `subcommands: [...]`
//      lists, so `TestSessionStartCommand` is `test-session start`;
//    · what each type REFERENCES — the other types of the package whose names appear in its code
//      (a file belongs to the type it is named after, `Type+Purpose.swift` included);
//    · what each type LAUNCHES — `ArmadorLaunchScanner`, completed by `ArmadorLaunchDeclarations`.
//  A FLOW is a non-command type that two or more subcommands reference directly and that launches
//  something itself or through the types it references; it gets a node of its own so the shared
//  work is drawn once. Every subcommand and flow then gets an edge to each tool it reaches through
//  types that are neither, and to each subcommand or flow it references on the way.
//

/// The subcommands of armador and what each one runs or reuses.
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
        let flows = Self.flows(passive: passive, commands: commandTypes, references: references, tools: launches.tools)
        self.flows = flows

        var nodes: [String: CommandGraphNode] = [:]
        for (type, name) in tree.subcommands {
            nodes[type] = .armador(name)
        }
        for type in flows {
            nodes[type] = .flow(type)
        }
        // A subcommand or flow reached on the way is an edge, not more tools: its own tools are drawn from it.
        let followed = passive.subtracting(flows)
        var edges: Set<CommandGraphEdge> = []
        for (type, node) in nodes {
            for target in Self.reach(from: type, through: followed, references: references) {
                if target != type, let other = nodes[target] {
                    edges.insert(CommandGraphEdge(node, other))
                } else if target == type || followed.contains(target) {
                    for tool in launches.tools[target] ?? [] {
                        edges.insert(CommandGraphEdge(node, .tool(tool)))
                    }
                }
            }
        }
        self.edges = edges
    }

    /// The tools each type launches (plumbing removed), and the launch problems.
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
            tools[file.owner, default: []].formUnion(sites.tools)
            for expression in sites.unresolved {
                let key = "\(file.name): \(expression)"
                if let declared = ArmadorLaunchDeclarations.nonLiteralSites[key] {
                    used.insert(key)
                    tools[file.owner, default: []].formUnion(declared)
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

    /// The passive types that two or more commands reference directly and that reach a tool.
    static func flows(passive: Set<String>,
                      commands: Set<String>,
                      references: [String: Set<String>],
                      tools: [String: Set<String>]) -> Set<String> {
        passive.filter { type in
            let users = commands.filter { references[$0]?.contains(type) == true }
            guard users.count >= 2 else {
                return false
            }
            return reach(from: type, through: passive, references: references).contains { !(tools[$0] ?? []).isEmpty }
        }
    }

    /// `start`, plus every type it references, followed only through `through` (a reached type
    /// outside it is included but not followed).
    static func reach(from start: String, through: Set<String>, references: [String: Set<String>]) -> Set<String> {
        var reached: Set<String> = [start]
        var pending = [start]
        while let type = pending.popLast() {
            for next in references[type] ?? [] where !reached.contains(next) {
                reached.insert(next)
                if through.contains(next) {
                    pending.append(next)
                }
            }
        }
        return reached
    }
}
