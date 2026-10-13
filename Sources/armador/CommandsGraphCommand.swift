//
//  CommandsGraphCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador commands-graph [--check]` — draw how the mise tasks, armador's subcommands, the
//  repository scripts and the external tools depend on each other, one diagram per section of
//  `documentation/reference/commands.md`, as Mermaid sources plus the SVGs `mmdr` renders from them
//  (Xcode's Markdown preview shows an embedded SVG; it does not render a mermaid fence). The graph is
//  derived (ArmadorCore `CommandsGraph`); this command is the I/O around it.
//
//  `--check` writes nothing: it fails when a committed `.mmd` differs from a fresh scan, when a
//  committed `.svg` differs from what mmdr renders from its `.mmd` (mmdr's output is byte-identical
//  run to run, so the comparison is exact), or when a diagram file is left that no group draws.
//  `mise run code-style-check` runs it, so a task added without regenerating the graph goes red.
//
//  Both runs also verify the page (ArmadorCore `CommandsDocumentImages`): each section with a
//  diagram opens with exactly its own image line, and no section links another's diagram or one no
//  group draws. The page is hand-maintained, so the command names the section and never edits it.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct CommandsGraphCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "commands-graph",
        abstract: "Draw how the mise tasks, armador subcommands and tools depend on each other (--check verifies)."
    )

    @Flag(name: .long, help: "Write nothing; fail when the committed diagrams differ from a fresh scan.")
    var check: Bool = false

    @Option(name: .long, help: "The mise task directory, relative to the repo root.")
    var tasks: String = "mise/tasks"

    @Option(name: .long, help: "armador's Swift sources, relative to the repo root.")
    var sources: String = "Projects/tools/Armador/Sources"

    @Option(name: .long, help: "The commands index whose sections group the diagrams, relative to the repo root.")
    var document: String = "documentation/reference/commands.md"

    @Option(name: .long, help: "The directory the diagrams are written to, relative to the repo root.")
    var output: String = "documentation/reference/commands-graph"

    /// The diagrams' directory as the page links it: `output` relative to the page's directory.
    private var linkDirectory: String {
        get throws {
            let pageDirectory = document.split(separator: "/").dropLast().joined(separator: "/")
            let prefix = pageDirectory.isEmpty ? "" : pageDirectory + "/"
            guard output.hasPrefix(prefix), output.count > prefix.count else {
                throw ValidationError("--output (\(output)) must be a directory below the page's own (\(pageDirectory))")
            }
            return String(output.dropFirst(prefix.count))
        }
    }

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        let text = try String(contentsOf: root.appendingPathComponent(document), encoding: .utf8)
        let graph = try CommandsGraph(taskFiles: taskFiles(root: root), sourceFiles: sourceFiles(root: root), document: text)
        guard graph.problems.isEmpty else {
            for problem in graph.problems {
                ArmadorLog.diagnostics.error("✗ \(problem)")
            }
            throw ExitCode(1)
        }
        report(graph)
        let directory = root.appendingPathComponent(output)
        let diagramsMatch = if check {
            try await verify(graph, in: directory)
        } else {
            try await write(graph, to: directory)
        }
        let imagesPlaced = try verifyImages(of: graph, in: text)
        guard diagramsMatch, imagesPlaced else {
            throw ExitCode(1)
        }
    }

    /// Log each section of the page that does not open with exactly its own diagram (the page is
    /// hand-maintained; this verifies it and never edits it); returns whether every one does.
    private func verifyImages(of graph: CommandsGraph, in text: String) throws -> Bool {
        let directory = try linkDirectory
        let images = CommandsDocumentImages(document: text, diagrams: graph.diagrams, directory: directory)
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
        let directory = root.appendingPathComponent(tasks)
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

    /// Every Swift file under the sources directory, by its path below it.
    private func sourceFiles(root: URL) throws -> [String: String] {
        let directory = root.appendingPathComponent(sources)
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
    private func verify(_ graph: CommandsGraph, in directory: URL) async throws -> Bool {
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
        ArmadorLog.output
            .info("✓ commands graph: \(graph.diagrams.count) diagrams match mise/tasks, the armador sources and \(document)")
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
