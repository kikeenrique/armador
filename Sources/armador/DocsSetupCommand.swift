//
//  DocsSetupCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs-setup` — the one-time warm-up for faster doc builds: warm Tuist's binary cache for
//  the external dependencies, then regenerate the workspace without opening Xcode. The argv and the
//  lines are ArmadorCore (``DocsSetupInvocation``); this command moves to the repo root and runs the
//  two tuist steps in order. The first that fails stops the run with tuist's exit code.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct DocsSetupCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "docs-setup",
        abstract: "One-time setup: warm Tuist's binary cache for external dependencies, then regenerate."
    )

    func run() async throws {
        let root = ReleaseLayout.fromEnvironment().root
        guard FileManager.default.changeCurrentDirectoryPath(root.path) else {
            ArmadorLog.diagnostics.error("✗ docs-setup: cannot enter \(root.path)")
            throw ExitCode(1)
        }
        do {
            for line in DocsSetupInvocation.warmLines {
                ArmadorLog.output.info("\(line)")
            }
            try await Shell.run("tuist", DocsSetupInvocation.warmArguments())
            ArmadorLog.output.info("\(DocsSetupInvocation.generateLine)")
            try await Shell.run("tuist", DocsSetupInvocation.generateArguments())
        } catch let error as CommandError {
            ArmadorLog.diagnostics.error("✗ `tuist \(error.arguments.joined(separator: " "))` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
        ArmadorLog.output.info("\(DocsSetupInvocation.doneLine)")
    }
}
