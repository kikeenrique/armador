//
//  CleanScratchCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador clean-scratch` — the prompt-free way to empty `build/` or `tmp/`, run only when the owner
/// asks, because `tmp/` holds the owner's files too.
///
/// The options, guards and plan are ArmadorCore's (`ScratchCleanOptions`, `ScratchCleanPlan`); this
/// resolves the root, removes the planned entries and logs (specs/build-and-commands.md § Style, docs,
/// housekeeping).
struct CleanScratchCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "clean-scratch",
        abstract: "Delete project-owned scratch (build/, tmp/): [--build|--tmp|--all] [--dry-run] [--keep NAME]."
    )

    @Argument(parsing: .allUnrecognized,
              help: "--build | --tmp (default) | --all, --dry-run, --keep NAME (repeatable), --root <path>.")
    var arguments: [String] = []

    func run() throws {
        do {
            let options = try ScratchCleanOptions.parse(arguments)
            let plan = try ScratchCleanPlan(root: root(options.root), options: options, fileSystem: .live)
            try plan.execute(dryRun: options.dryRun,
                             remove: { try FileManager.default.removeItem(atPath: $0) },
                             emit: { ArmadorLog.output.info("\($0)") })
        } catch let error as ScratchCleanError {
            ArmadorLog.diagnostics.error("\(error.message)")
            throw ExitCode(error.exitCode)
        } catch {
            // A delete that failed part-way.
            ArmadorLog.diagnostics.error("clean-scratch: \(error.localizedDescription)")
            throw ExitCode(1)
        }
    }

    /// The project root, absolute and standardised (a relative `--root` resolves against the working
    /// directory); empty when every source is.
    private func root(_ given: String?) -> String {
        let environment = ProcessInfo.processInfo.environment
        let path = given
            ?? environment["MISE_PROJECT_ROOT"]
            ?? environment["MISE_CONFIG_ROOT"]
            ?? FileManager.default.currentDirectoryPath
        guard !path.isEmpty else {
            return ""
        }
        return URL(fileURLWithPath: path).standardizedFileURL.path
    }
}
