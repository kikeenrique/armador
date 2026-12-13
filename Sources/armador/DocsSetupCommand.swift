//
//  DocsSetupCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador docs-setup` — the one-time warm-up for faster doc builds: Tuist's binary cache for the
//  external dependencies, then a regenerate (`DocsSetupInvocation`).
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
            ArmadorLog.diagnostics.error("✗ `\(error.shownCommand)` failed (exit \(error.exitCode))")
            throw ExitCode(error.exitCode)
        }
        ArmadorLog.output.info("\(DocsSetupInvocation.doneLine)")
    }
}
