//
//  ModulesGraphCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador modules-graph` — the Tuist product graph as `modules-graph.png` in the DocC catalog of the
//  app's own module (the default scheme's app target); the argv is ArmadorCore's `ModulesGraphInvocation`
//  (specs/build-and-commands.md § Style, docs, housekeeping).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct ModulesGraphCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "modules-graph",
        abstract: "Render the Tuist module graph to modules-graph.png in the app module's DocC catalog."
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
