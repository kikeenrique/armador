//
//  DiagramsCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador diagrams` — renders each module's Mermaid sources to PNG in its catalog's resources with
/// mmdr; discovery and the argv are ArmadorCore's `DiagramSources` (specs/build-and-commands.md
/// § Style, docs, housekeeping).
struct DiagramsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "diagrams",
        abstract: "Render Mermaid diagrams to PNG with mmdr: [Module] (--list: the modules that have them)."
    )

    @Argument(parsing: .allUnrecognized, help: "A module name, or --list.")
    var arguments: [String] = []

    func run() async throws {
        let projects = ReleaseLayout.fromEnvironment().root.appendingPathComponent(ModulesLocation.directory)
        if arguments.contains("--list") {
            print(DiagramSources.listLines(DiagramSources.modules(projectsDirectory: projects)).joined(separator: "\n"))
            return
        }
        guard ExecutableSearchPath.locate("mmdr", path: ProcessInfo.processInfo.environment["PATH"]) != nil else {
            ArmadorLog.diagnostics.error("mmdr not found. Install: mise install")
            throw ExitCode(1)
        }
        let filter = arguments.first { !$0.hasPrefix("-") }
        let modules = DiagramSources.modules(projectsDirectory: projects, filter: filter)
        guard !modules.isEmpty else {
            let message = DiagramSources.noSourcesMessage(filter: filter)
            ArmadorLog.output.info("\(message)")
            return
        }
        var total = 0
        for module in modules {
            var rendered = 0
            for source in module.sources {
                if await render(source) {
                    rendered += 1
                } else {
                    ArmadorLog.output.warning("failed to render \(source.lastPathComponent)")
                }
            }
            ArmadorLog.output.info("[\(module.name)] \(rendered)/\(module.sources.count) diagram(s) rendered")
            total += rendered
        }
        ArmadorLog.output.info("Done. \(total) diagram(s) total.")
    }

    /// Renders one source into its catalog's resources; `false` when it has no catalog or mmdr fails.
    private func render(_ source: URL) async -> Bool {
        guard let resources = DiagramSources.resourcesDirectory(for: source) else {
            return false
        }
        try? FileManager.default.createDirectory(at: resources, withIntermediateDirectories: true)
        let png = DiagramSources.pngFile(for: source, in: resources)
        do {
            try await Shell.run("mmdr", DiagramSources.mmdrArguments(source: source, png: png), echo: false, stream: false)
            return true
        } catch {
            return false
        }
    }
}
