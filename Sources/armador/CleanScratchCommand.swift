//
//  CleanScratchCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador clean-scratch [--build|--tmp|--all] [--dry-run] [--keep NAME]… [--root <path>]` — the
//  sanctioned, prompt-free way for an agent to empty `build/` and/or `tmp/` under the project root
//  (`rm -rf` from an agent's shell is prompt-gated on purpose; `mise` is allowlisted). It runs only
//  when the owner asks: `tmp/` holds the owner's own files too.
//
//  The arguments, the guards and the plan are ArmadorCore (`ScratchCleanOptions`, `ScratchCleanPlan`);
//  this command resolves the root, removes the planned entries and logs. Every guard is checked for
//  the whole plan before the first delete. Exit 2 is a usage error, 3 a refusal, 1 a delete that
//  failed. The root is `--root`, else `MISE_PROJECT_ROOT`, else `MISE_CONFIG_ROOT`, else the working
//  directory — the shell task's order.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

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
            // A delete that failed part-way (the shell task's `rm -rf` under `set -e` exited 1 too).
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
