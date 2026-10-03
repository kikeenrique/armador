//
//  SimGrantMicrophoneCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-grant-microphone [--apply]` — pre-allow the microphone for the simulator's
//  `SimulatorTrampoline` in the current user's privacy database (`TCC.db`), the way GitHub's macOS runner
//  image does, so booting a visionOS simulator raises no prompt and backboardd does not abort in a loop
//  (gotchas § the visionOS simulator's backboardd aborts in a loop …). Dry run by default: it reads the
//  current state and prints the statement it would run. `--apply` writes it and reads the row back.
//  A database macOS will not let this process open fails the run with the reason — never a silent success.
//  macOS only; the process calls sit behind `#if os(macOS)` so the package still compiles on Linux.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimGrantMicrophoneCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-grant-microphone",
        abstract: "Allow the simulator's microphone access in the user's privacy database (dry run unless --apply)."
    )

    @Flag(name: .customLong("apply"),
          help: "Write the grant. Without it the command only reads and prints what it would run.")
    var apply = false

    func run() throws {
        #if os(macOS)
            let databasePath = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent(MicrophoneGrantPlan.databaseRelativePath)
                .path
            let display = MicrophoneGrantPlan.databaseDisplayPath

            let state = try readState(databasePath: databasePath, display: display)
            ArmadorLog.output.info("· \(MicrophoneGrantPlan.client) microphone in \(display): \(state.summary)")

            switch MicrophoneGrantPlan.decision(for: state) {
            case .alreadyAllowed:
                ArmadorLog.output.info("✓ already allowed, nothing to do")
            case .grant:
                let statement = MicrophoneGrantPlan.grantStatement(now: Date())
                guard apply else {
                    ArmadorLog.output.info("· dry run, nothing written. With --apply it would run:")
                    ArmadorLog.output.info("  sqlite3 \"\(display)\" \"\(statement)\"")
                    return
                }
                ArmadorLog.output.info("→ writing the grant: \(statement)")
                try runSQLite(
                    databasePath: databasePath,
                    display: display,
                    statement: statement,
                    readOnly: false,
                    action: "write to"
                )
                let after = try readState(databasePath: databasePath, display: display)
                guard after == .allowed else {
                    throw MicrophoneGrantError.verificationFailed(state: after)
                }
                ArmadorLog.output.info("✓ microphone allowed for \(MicrophoneGrantPlan.client) (read back from \(display))")
            }
        #else
            throw MicrophoneGrantError.unsupportedHost
        #endif
    }

    #if os(macOS)
        private func readState(databasePath: String, display: String) throws -> MicrophoneGrantState {
            let output = try runSQLite(
                databasePath: databasePath,
                display: display,
                statement: MicrophoneGrantPlan.readStatement,
                readOnly: true,
                action: "read"
            )
            return try MicrophoneGrantPlan.state(fromReadOutput: output)
        }

        @discardableResult
        private func runSQLite(databasePath: String,
                               display: String,
                               statement: String,
                               readOnly: Bool,
                               action: String) throws -> String {
            do {
                let arguments = MicrophoneGrantPlan.sqliteArguments(
                    databasePath: databasePath,
                    statement: statement,
                    readOnly: readOnly
                )
                return try Shell.run("sqlite3", arguments, echo: false, stream: false, timeout: 30)
            } catch let error as CommandError {
                throw MicrophoneGrantError.databaseNotAccessible(path: display, action: action, sqliteOutput: error.output)
            }
        }
    #endif
}
