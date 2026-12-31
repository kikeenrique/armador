//
//  CommandsGraphCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador commands-graph` — the I/O around ArmadorCore's `CommandsGraph`: one Mermaid source and its
/// mmdr SVG per section of `commands.md`, and a check of the page's image lines, which it never edits
/// (specs/build-and-commands.md § Style, docs, housekeeping).
struct CommandsGraphCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "commands-graph",
        abstract: "Draw how the mise tasks, armador subcommands and tools depend on each other (--check verifies)."
    )

    @Flag(name: .long, help: "Write nothing; fail when the committed diagrams differ from a fresh scan.")
    var check: Bool = false

    @Option(name: .long, help: "The mise task directory, relative to the repo root or absolute.")
    var tasks: String = "mise/tasks"

    @Option(name: .long, help: """
    armador's Swift sources, relative to the repo root or absolute (absent: subcommands only, no tools).
    """)
    var sources: String = "Sources"

    @Option(name: .long, help: """
    The commands index whose sections group the diagrams, relative to the repo root or absolute.
    """)
    var document: String = "documentation/reference/commands.md"

    @Option(name: .long, help: """
    The directory the diagrams are written to, relative to the repo root or absolute; below the index's own.
    """)
    var output: String = "documentation/reference/commands-graph"

    /// The name paths of `command`'s runnable subcommands, from below `command` down.
    private static func subcommandPaths(of command: any ParsableCommand.Type) -> [[String]] {
        command.configuration.subcommands.flatMap { child -> [[String]] in
            let name = child._commandName
            let nested = subcommandPaths(of: child)
            return nested.isEmpty ? [[name]] : nested.map { [name] + $0 }
        }
    }

    /// The mise task directory `--tasks` names.
    func tasksURL(root: URL) -> URL {
        RepositoryPath.url(tasks, root: root)
    }

    /// The sources directory `--sources` names.
    func sourcesURL(root: URL) -> URL {
        RepositoryPath.url(sources, root: root)
    }

    /// The commands index `--document` names.
    func documentURL(root: URL) -> URL {
        RepositoryPath.url(document, root: root)
    }

    /// The diagrams' directory `--output` names.
    func outputURL(root: URL) -> URL {
        RepositoryPath.url(output, root: root)
    }

    /// The diagrams' directory as the page links it: relative to the page's directory, so the page holds no
    /// path of this machine wherever the two are.
    func linkDirectory(root: URL) throws -> String {
        let pageDirectory = documentURL(root: root).deletingLastPathComponent()
        guard let link = RepositoryPath.relative(outputURL(root: root), to: pageDirectory), !link.isEmpty else {
            throw ValidationError("--output (\(output)) must be a directory below the one that holds --document (\(document))")
        }
        return link
    }

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        let linkDirectory = try linkDirectory(root: root)
        let documentURL = documentURL(root: root)
        let documentText = FileManager.default.fileExists(atPath: documentURL.path)
            ? try String(contentsOf: documentURL, encoding: .utf8)
            : nil
        if let lines = CommandsGraph.missingDocumentLines(document: document, documentText: documentText) {
            for line in lines {
                ArmadorLog.diagnostics.error("\(line)")
            }
            throw ExitCode(1)
        }
        var tasksIsDirectory: ObjCBool = false
        let tasksExists = FileManager.default.fileExists(atPath: tasksURL(root: root).path,
                                                         isDirectory: &tasksIsDirectory)
        if let lines = CommandsGraph.missingTasksDirectoryLines(tasksDirectory: tasks,
                                                                isDirectory: tasksExists && tasksIsDirectory.boolValue) {
            for line in lines {
                ArmadorLog.diagnostics.error("\(line)")
            }
            throw ExitCode(1)
        }
        let text = documentText ?? ""
        let graph = try CommandsGraph(taskFiles: taskFiles(root: root), armador: armadorGraph(root: root), document: text)
        guard graph.problems.isEmpty else {
            for problem in graph.problems {
                ArmadorLog.diagnostics.error("✗ \(problem)")
            }
            throw ExitCode(1)
        }
        report(graph)
        let directory = outputURL(root: root)
        let diagramsMatch = if check {
            try await verify(graph, in: directory, sourcesRead: sourcesPresent(root: root))
        } else {
            try await write(graph, to: directory)
        }
        let imagesPlaced = verifyImages(of: graph, in: text, linkDirectory: linkDirectory)
        guard diagramsMatch, imagesPlaced else {
            throw ExitCode(1)
        }
    }

    /// Log each section of the page that does not open with exactly its own diagram (the page is
    /// hand-maintained; this verifies it and never edits it); returns whether every one does.
    private func verifyImages(of graph: CommandsGraph, in text: String, linkDirectory: String) -> Bool {
        let images = CommandsDocumentImages(document: text, diagrams: graph.diagrams, directory: linkDirectory)
        guard images.problems.isEmpty else {
            for problem in images.problems {
                ArmadorLog.diagnostics.error("✗ \(document) \(problem)")
            }
            return false
        }
        let placed = graph.diagrams.filter { $0.title != CommandsDocumentGroup.otherTitle }.count
        ArmadorLog.output.info("✓ commands graph: \(placed) sections of \(document) open with their own diagram")
        return true
    }

    /// Every file of the task directory, by name.
    private func taskFiles(root: URL) throws -> [String: String] {
        let directory = tasksURL(root: root)
        var files: [String: String] = [:]
        for name in try FileManager.default.contentsOfDirectory(atPath: directory.path) where !name.hasPrefix(".") {
            var isDirectory: ObjCBool = false
            let url = directory.appendingPathComponent(name)
            guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
                continue
            }
            files[name] = try String(contentsOf: url, encoding: .utf8)
        }
        return files
    }

    /// armador's graph from its sources, or, where they are absent (an app that installs the prebuilt
    /// binary), the reduced graph of this binary's own subcommands, without what each one runs.
    private func armadorGraph(root: URL) throws -> ArmadorCommandGraph {
        guard sourcesPresent(root: root) else {
            ArmadorLog.output.info(
                "· \(sources): no armador sources (a prebuilt armador) — drawing tasks → subcommands only, without the tools"
            )
            return ArmadorCommandGraph(subcommandPaths: Self.subcommandPaths(of: Armador.self))
        }
        let files = try sourceFiles(root: root)
        return ArmadorCommandGraph(files: files.keys.sorted().map { ArmadorSourceFile(path: $0, text: files[$0] ?? "") })
    }

    /// Whether the sources directory exists; without it the graph is the reduced one.
    private func sourcesPresent(root: URL) -> Bool {
        var isDirectory: ObjCBool = false
        let path = sourcesURL(root: root).path
        return FileManager.default.fileExists(atPath: path, isDirectory: &isDirectory) && isDirectory.boolValue
    }

    /// Every Swift file under the sources directory, by its path below it.
    private func sourceFiles(root: URL) throws -> [String: String] {
        let directory = sourcesURL(root: root)
        var files: [String: String] = [:]
        let paths = FileManager.default.enumerator(atPath: directory.path)?.compactMap { $0 as? String } ?? []
        for path in paths where path.hasSuffix(".swift") {
            files[path] = try String(contentsOf: directory.appendingPathComponent(path), encoding: .utf8)
        }
        return files
    }

    /// Write each diagram's `.mmd` and `.svg` where they changed, and remove the ones no group draws;
    /// always returns `true` (a write leaves the diagrams matching).
    private func write(_ graph: CommandsGraph, to directory: URL) async throws -> Bool {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        var drawn: Set<String> = []
        for diagram in graph.diagrams {
            let source = directory.appendingPathComponent("\(diagram.slug).mmd")
            let image = directory.appendingPathComponent("\(diagram.slug).svg")
            drawn.formUnion([source.lastPathComponent, image.lastPathComponent])
            let sourceChanged = try writeIfChanged(diagram.mermaid, to: source)
            let imageChanged = try await writeIfChanged(render(source), to: image)
            let state = sourceChanged || imageChanged ? "updated" : "unchanged"
            ArmadorLog.output.info("✓ \(diagram.slug): \(diagram.nodes.count) nodes, \(diagram.edges.count) edges (\(state))")
        }
        for name in try diagramFiles(in: directory) where !drawn.contains(name) {
            try FileManager.default.removeItem(at: directory.appendingPathComponent(name))
            ArmadorLog.output.info("✓ removed \(output)/\(name) — no group draws it")
        }
        return true
    }

    /// Log each file whose committed diagram is not what a fresh scan writes; returns whether all match.
    private func verify(_ graph: CommandsGraph, in directory: URL, sourcesRead: Bool) async throws -> Bool {
        var stale: [String] = []
        var drawn: Set<String> = []
        for diagram in graph.diagrams {
            let source = directory.appendingPathComponent("\(diagram.slug).mmd")
            let image = directory.appendingPathComponent("\(diagram.slug).svg")
            drawn.formUnion([source.lastPathComponent, image.lastPathComponent])
            guard (try? String(contentsOf: source, encoding: .utf8)) == diagram.mermaid else {
                stale.append("\(output)/\(source.lastPathComponent)")
                continue
            }
            if try await (try? String(contentsOf: image, encoding: .utf8)) != render(source) {
                stale.append("\(output)/\(image.lastPathComponent)")
            }
        }
        let existing = (try? diagramFiles(in: directory)) ?? []
        stale += existing.filter { !drawn.contains($0) }.map { "\(output)/\($0) (no group draws it)" }
        guard stale.isEmpty else {
            for path in stale {
                ArmadorLog.diagnostics.error("✗ commands graph out of date: \(path)")
            }
            ArmadorLog.diagnostics.error("✗ regenerate it: mise run commands-graph")
            return false
        }
        let line = CommandsGraph.checkPassedLine(diagramCount: graph.diagrams.count,
                                                 tasksDirectory: tasks,
                                                 sourcesRead: sourcesRead,
                                                 document: document)
        ArmadorLog.output.info("✓ \(line)")
        return true
    }

    /// Notes that are not failures: tasks the index never mentions, and tasks whose body is not read.
    private func report(_ graph: CommandsGraph) {
        if let other = graph.groups.first(where: { $0.title == CommandsDocumentGroup.otherTitle }) {
            let names = other.tasks.map { "mise run \($0)" } + other.subcommands.map { "armador \($0)" }
            ArmadorLog.diagnostics.warning(
                "⚠︎ \(names.joined(separator: ", ")): in no section of \(document) — drawn under \(other.title)"
            )
        }
        for task in graph.unscannedTasks {
            ArmadorLog.output.info("· \(task.name): a \(task.interpreter) script — drawn without what it runs")
        }
    }

    /// The `.mmd` and `.svg` files in `directory`, or none when it does not exist.
    private func diagramFiles(in directory: URL) throws -> [String] {
        guard FileManager.default.fileExists(atPath: directory.path) else {
            return []
        }
        return try FileManager.default
            .contentsOfDirectory(atPath: directory.path)
            .filter { $0.hasSuffix(".mmd") || $0.hasSuffix(".svg") }
            .sorted()
    }

    /// Write `text` to `url` unless it already holds exactly that; returns whether it wrote.
    private func writeIfChanged(_ text: String, to url: URL) throws -> Bool {
        guard (try? String(contentsOf: url, encoding: .utf8)) != text else {
            return false
        }
        try text.write(to: url, atomically: true, encoding: .utf8)
        return true
    }

    /// The SVG mmdr renders from the Mermaid file at `source` (its stdout; its stderr passes through).
    private func render(_ source: URL) async throws -> String {
        do {
            return try await Shell.run("mmdr", ["-i", source.path], echo: false, stream: false, mergeStandardError: false)
        } catch let error as CommandError {
            ArmadorLog.diagnostics
                .error(
                    "✗ mmdr could not render \(source.lastPathComponent) (exit \(error.exitCode)) — is it installed? mise install"
                )
            throw ExitCode(2)
        }
    }
}
