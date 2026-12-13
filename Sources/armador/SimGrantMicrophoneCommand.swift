//
//  SimGrantMicrophoneCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador sim-grant-microphone` — pre-allows the microphone for the simulator's `SimulatorTrampoline`
/// in the user's privacy database, as GitHub's macOS runner image does, so a visionOS simulator raises
/// no prompt and its backboardd does not abort in a loop.
///
/// Dry run unless `--apply`; a database macOS refuses to open fails the run with the reason, never a
/// silent success. This file writes the legacy per-user database with `sqlite3`; where it is missing
/// (macOS 27), `+ProtectedDatabase` takes over. The OS calls sit behind `#if os(macOS)` so the package
/// compiles on Linux (specs/build-and-commands.md § Run, screenshot, inspect; ADR-0008).
struct SimGrantMicrophoneCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-grant-microphone",
        abstract: "Allow the simulator's microphone access in the user's privacy database (dry run unless --apply)."
    )

    @Flag(name: .customLong("apply"),
          help: "Write the grant. Without it the command only reads and prints what it would run.")
    var apply = false

    func run() async throws {
        #if os(macOS)
            let databasePath = FileManager.default
                .homeDirectoryForCurrentUser
                .appendingPathComponent(MicrophoneGrantPlan.databaseRelativePath)
                .path
            let display = MicrophoneGrantPlan.databaseDisplayPath

            switch databaseStatus(databasePath: databasePath) {
            case .present:
                break
            case .missing:
                try await grantInProtectedContainer(legacyDisplay: display)
                return
            case let .protected(code):
                let reason = String(cString: strerror(code))
                ArmadorLog.output.info("· \(display) may exist but macOS refuses to show it (\(reason)); trying sqlite3")
            }

            let state = try await readState(databasePath: databasePath, display: display)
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
                try await runSQLite(
                    databasePath: databasePath,
                    display: display,
                    statement: statement,
                    readOnly: false,
                    action: "write to"
                )
                let after = try await readState(databasePath: databasePath, display: display)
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
        /// The legacy path's status by `access(2)`'s `errno`: `FileManager.fileExists` answers `false` for
        /// a protected file too, hiding the difference this check exists for.
        private func databaseStatus(databasePath: String) -> MicrophoneGrantDatabaseStatus {
            let result = access(databasePath, F_OK)
            return MicrophoneGrantDatabaseStatus(accessErrno: result == 0 ? 0 : errno)
        }

        private func readState(databasePath: String, display: String) async throws -> MicrophoneGrantState {
            let output = try await runSQLite(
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
                               action: String) async throws -> String {
            do {
                let arguments = MicrophoneGrantPlan.sqliteArguments(
                    databasePath: databasePath,
                    statement: statement,
                    readOnly: readOnly
                )
                return try await Shell.run("sqlite3", arguments, echo: false, stream: false, timeout: 30)
            } catch let error as CommandError {
                throw MicrophoneGrantError.databaseNotAccessible(path: display, action: action, sqliteOutput: error.output)
            }
        }
    #endif
}
