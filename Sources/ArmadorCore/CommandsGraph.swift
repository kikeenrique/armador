//
//  CommandsGraph.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The commands graph of the repository, split into one diagram per section of the commands index.
///
/// A diagram follows its group's commands through armador subcommands and flows; a task of another
/// group is drawn but not expanded, because its own diagram shows what it runs.
public struct CommandsGraph: Sendable {
    /// Every task, scanned, sorted by name.
    public let tasks: [MiseTaskShim]
    /// armador's subcommands and what they run.
    public let armador: ArmadorCommandGraph
    /// The groups the diagrams follow.
    public let groups: [CommandsDocumentGroup]
    /// One diagram per group, in group order.
    public let diagrams: [CommandsGraphDiagram]
    /// Why the graph is incomplete or a task is wrong; empty when all is well.
    public let problems: [CommandsGraphError]

    /// Every edge of the graph: tasks' and armador's.
    public let edges: Set<CommandGraphEdge>

    /// The tasks whose body was not read (not a shell script).
    public var unscannedTasks: [MiseTaskShim] {
        tasks.filter { !$0.scanned }
    }

    /// Derive the graph. `taskFiles` maps a task name to its file's text, `sourceFiles` an armador
    /// source file's path to its text, and `document` is the commands index.
    public init(taskFiles: [String: String], sourceFiles: [String: String], document: String) {
        let sources = sourceFiles.keys.sorted().map { path in
            ArmadorSourceFile(path: path, text: sourceFiles[path] ?? "")
        }
        self.init(taskFiles: taskFiles, armador: ArmadorCommandGraph(files: sources), document: document)
    }

    /// Derive the graph from tasks and an armador graph already derived, such as the reduced one of a
    /// prebuilt armador (``ArmadorCommandGraph/init(subcommandPaths:)``).
    public init(taskFiles: [String: String], armador: ArmadorCommandGraph, document: String) {
        self.armador = armador
        let armadorGroups = armador.groups
        tasks = taskFiles.keys.sorted().map { name in
            MiseTaskScanner.scan(name: name, text: taskFiles[name] ?? "", armadorGroups: armadorGroups)
        }
        problems = armador.problems + Self.taskProblems(tasks, armador: armador)
        edges = armador.edges.union(tasks.flatMap { task in
            task.invocations.map { CommandGraphEdge(.task(task.name), $0) }
        })
        let adjacency = Dictionary(grouping: edges, by: \.from)
        // A subcommand some task runs is drawn through that task; only the ones no task reaches
        // (`armador xcode-pin`, `armador sim-ensure`) need a place of their own.
        let wrapped = Set(Self.reachable(from: tasks.map { .task($0.name) }, adjacency: adjacency).nodes)
        let unwrapped = armador.subcommands.values.filter { !wrapped.contains(.armador($0)) }
        groups = CommandsDocumentGroup.groups(in: document, tasks: tasks.map(\.name), subcommands: unwrapped)
        diagrams = groups.map { group in
            let roots = group.tasks.map(CommandGraphNode.task) + group.subcommands.map(CommandGraphNode.armador)
            let selected = Self.reachable(from: roots, adjacency: adjacency)
            return CommandsGraphDiagram(title: group.title, slug: group.slug, nodes: selected.nodes, edges: selected.edges)
        }
    }

    /// The line a passing `--check` prints: what the `diagramCount` committed diagrams were compared
    /// against. `sourcesRead` is false in the reduced mode, where armador's side comes from the running
    /// binary's subcommands rather than from its sources.
    public static func checkPassedLine(diagramCount: Int,
                                       tasksDirectory: String,
                                       sourcesRead: Bool,
                                       document: String) -> String {
        let armadorSide = sourcesRead ? "the armador sources" : "this armador's subcommands"
        return "commands graph: \(diagramCount) diagrams match \(tasksDirectory), \(armadorSide) and \(document)"
    }

    /// The lines that stop both modes when the commands index is absent; `nil` when `documentText` was
    /// read. Neither mode creates the page, because it is hand-maintained: the lines name the missing
    /// path and what the page must hold before a diagram can be drawn.
    public static func missingDocumentLines(document: String, documentText: String?) -> [String]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (nothing stops) is not empty (stop with no line)
        guard documentText == nil else {
            return nil
        }
        return [
            "✗ \(document) is missing: commands-graph draws one diagram per `##` section of it, and never writes it.",
            "  Create it with a `##` section per group of commands, each listing its tasks on lines that start "
                + "`mise run <task>`, then run `mise run commands-graph` and paste the image line it asks for "
                + "under each heading (`--document` names another page)."
        ]
    }

    /// The lines that stop both modes when the task directory is absent; `nil` when `isDirectory` says
    /// it exists as a directory. Neither mode creates it: the lines name the missing path and what it
    /// must hold for a task to be drawn.
    public static func missingTasksDirectoryLines(tasksDirectory: String, isDirectory: Bool) -> [String]? {
        // swiftlint:disable:previous discouraged_optional_collection - nil (nothing stops) is not empty (stop with no line)
        guard !isDirectory else {
            return nil
        }
        return [
            "✗ \(tasksDirectory) is missing: commands-graph reads one file per mise task from that folder, and never "
                + "creates it.",
            "  Move the tasks into it, one executable file per task (a `[tasks]` table in mise.toml is not read), "
                + "then run `mise run commands-graph` (`--tasks` names another folder)."
        ]
    }

    /// Tasks that run an armador subcommand that does not exist, or a task that has no file.
    static func taskProblems(_ tasks: [MiseTaskShim], armador: ArmadorCommandGraph) -> [CommandsGraphError] {
        let names = Set(tasks.map(\.name))
        let subcommands = Set(armador.subcommands.values)
        return tasks.flatMap { task in
            task.invocations.compactMap { node -> CommandsGraphError? in
                switch node.kind {
                case .armador where !subcommands.contains(node.name):
                    .unknownArmadorSubcommand(task: task.name, subcommand: node.name)
                case .task where !names.contains(node.name):
                    .unknownTask(task: task.name, reference: node.name)
                case .task,
                     .armador,
                     .flow,
                     .script,
                     .tool:
                    nil
                }
            }
        }
    }

    /// The roots, everything they run, and onward through armador subcommands and flows only.
    static func reachable(from roots: [CommandGraphNode], adjacency: [CommandGraphNode: [CommandGraphEdge]])
        -> (nodes: [CommandGraphNode], edges: [CommandGraphEdge]) {
        var nodes = Set(roots)
        var expanded = Set(roots)
        var edges: Set<CommandGraphEdge> = []
        var pending = roots
        while let node = pending.popLast() {
            for edge in adjacency[node] ?? [] {
                edges.insert(edge)
                nodes.insert(edge.to)
                let expands = edge.to.kind == .armador || edge.to.kind == .flow
                if expands, !expanded.contains(edge.to) {
                    expanded.insert(edge.to)
                    pending.append(edge.to)
                }
            }
        }
        return (Array(nodes), Array(edges))
    }
}
