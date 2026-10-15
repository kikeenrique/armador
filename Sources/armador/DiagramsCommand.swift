//
//  DiagramsCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador diagrams [Module] [--list]` — render every module's Mermaid `.mmd` sources under
//  `Projects/<Module>/Sources/` to PNG in the sibling `.docc/Resources/` with mmdr, or one module's
//  only. `--list` prints the modules that have diagram sources and their counts, raw, and renders
//  nothing. Discovery and the mmdr argv are ArmadorCore (`DiagramSources`); this command runs mmdr
//  once per source and logs one line per module and a total.
//
//  The arguments are read by hand, as the script did: `--list` anywhere lists; otherwise the first
//  argument not starting with `-` names the module. mmdr missing from `PATH` exits 1 before anything
//  renders; a diagram that fails to render is a warning, and the run still exits 0. mmdr's own output
//  is not shown.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct DiagramsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "diagrams",
        abstract: "Render Mermaid diagrams to PNG with mmdr: [Module] (--list: the modules that have them)."
    )

    @Argument(parsing: .allUnrecognized, help: "A module name, or --list.")
    var arguments: [String] = []

    func run() async throws {
        let projects = ReleaseLayout.fromEnvironment().root.appendingPathComponent("Projects")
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
            let message = filter.map { "No .mmd files found in Projects/\($0)/Sources/" } ?? "No .mmd files found in any module."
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
