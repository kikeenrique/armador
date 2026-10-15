//
//  ModulesGraphCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador modules-graph` — render the Tuist product graph into the Application DocC catalog's
//  resources as `modules-graph.png`. The `tuist graph` argv and the paths are ArmadorCore
//  (`ModulesGraphInvocation`); this command creates the directory, runs tuist, and renames its
//  `graph.png`. A tuist failure exits with tuist's own code.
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
            try await Shell.run("tuist", ModulesGraphInvocation.tuistArguments(projectPath: root.path,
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
