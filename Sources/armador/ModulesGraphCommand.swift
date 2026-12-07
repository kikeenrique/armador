//
//  ModulesGraphCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador modules-graph` — the Tuist product graph as the Application catalog's `modules-graph.png`;
//  the argv is ArmadorCore's `ModulesGraphInvocation` (specs/build-and-commands.md § Style, docs,
//  housekeeping).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct ModulesGraphCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "modules-graph",
        abstract: "Render the Tuist module graph to Application.docc/Resources/modules-graph.png."
    )

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        let directory = root.appendingPathComponent(ModulesGraphInvocation.outputDirectory)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        do {
            let project = WorkspaceLocation.directoryURL(in: root)
            try await Shell.run("tuist", ModulesGraphInvocation.tuistArguments(projectPath: project.path,
                                                                               outputDirectory: directory.path))
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ tuist graph failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
        let generated = directory.appendingPathComponent(ModulesGraphInvocation.generatedFile)
        let output = directory.appendingPathComponent(ModulesGraphInvocation.outputFile)
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }
        try FileManager.default.moveItem(at: generated, to: output)
        ArmadorLog.output.info("Generated: \(ModulesGraphInvocation.outputPath)")
    }
}
