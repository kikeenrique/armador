//
//  SimGrantMicrophoneCommand+ProtectedDatabase.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The macOS 27 path of `armador sim-grant-microphone`, where the per-user database lives in a
//  `tccd`-owned protected container. It does what GitHub's macOS 27 image script does
//  (`configure-tccdb-macos-27.sh`), but only through `sudo -n`, so a host without password-free sudo
//  fails at once with nothing changed (specs/build-and-commands.md § Run, screenshot, inspect). Why
//  armador writes a macOS consent database at all, and the limits: ADR-0008.
//  Members are internal, not `private`, only because they live in this extension file.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

#if os(macOS)
    extension SimGrantMicrophoneCommand {
        /// The whole macOS 27 path, entered when the legacy database is missing.
        func grantInProtectedContainer(legacyDisplay: String) async throws {
            ArmadorLog.output.info("""
            · \(legacyDisplay) does not exist (the macOS 27 layout). Looking in \(ProtectedTCCDatabasePlan.containerBase) \
            through password-free sudo, as the CI runners grant it — this relies on TCC's undocumented on-disk layout
            """)
            let userDatabase = try await resolveContainerDatabase(legacyDisplay: legacyDisplay)
            ArmadorLog.output.info("· per-user privacy database: \(userDatabase)")

            let microphone = try await readSudo(databasePath: userDatabase, statement: MicrophoneGrantPlan.readStatement)
            ArmadorLog.output.info("· \(MicrophoneGrantPlan.client) microphone: \(microphone.summary)")

            guard MicrophoneGrantPlan.decision(for: microphone) == .grant else {
                ArmadorLog.output.info("✓ already allowed, nothing to do (tccd left running)")
                return
            }
            let microphoneWrite = ProtectedTCCDatabasePlan.sqliteArguments(
                databasePath: userDatabase,
                statement: TCCAccessStatements.microphoneGrant(now: Date()),
                readOnly: false
            )
            guard apply else {
                ArmadorLog.output.info("· dry run, nothing written. With --apply it would run:")
                ArmadorLog.output.info("  \(ProtectedTCCDatabasePlan.displayCommand(microphoneWrite))")
                ArmadorLog.output.info("  \(ProtectedTCCDatabasePlan.displayCommand(ProtectedTCCDatabasePlan.killTCCDArguments))")
                ArmadorLog.output.info("  (the write is read back with the same sudo -n sqlite3 -readonly query)")
                return
            }

            ArmadorLog.output.info("→ \(ProtectedTCCDatabasePlan.displayCommand(microphoneWrite))")
            try await runSudo(microphoneWrite, display: userDatabase, action: "write to")
            let after = try await readSudo(databasePath: userDatabase, statement: MicrophoneGrantPlan.readStatement)
            guard after == .allowed else {
                throw MicrophoneGrantError.verificationFailed(state: after)
            }
            ArmadorLog.output.info("✓ microphone allowed for \(MicrophoneGrantPlan.client) (read back)")
            try await restartTCCD()
        }

        /// Find the per-user database in the container; when several, keep the one `tccd` has open.
        func resolveContainerDatabase(legacyDisplay: String) async throws -> String {
            let findOutput: String
            do {
                findOutput = try await runSudoRaw(ProtectedTCCDatabasePlan.findArguments, timeout: 60)
            } catch let error as CommandError {
                // `find` exits non-zero when one folder could not be read, yet may still have printed the
                // database; only a run that printed none is a failure.
                guard !ProtectedTCCDatabasePlan.databasePaths(fromFindOutput: error.output).isEmpty else {
                    throw MicrophoneGrantError.containerSearchFailed(output: error.output)
                }
                ArmadorLog.diagnostics.warning("⚠︎ find exited \(error.exitCode) but printed a database; using it")
                findOutput = error.output
            }
            let candidates = ProtectedTCCDatabasePlan.databasePaths(fromFindOutput: findOutput)
            ArmadorLog.output.info("· find: \(candidates.count) per-user database(s) in the container")

            var openPaths: [String] = []
            if candidates.count > 1 {
                let lsofOutput: String
                do {
                    lsofOutput = try await runSudoRaw(ProtectedTCCDatabasePlan.lsofArguments, timeout: 60)
                } catch let error as CommandError {
                    // `lsof` exits 1 when one of its lookups fails, with the open files still printed.
                    lsofOutput = error.output
                }
                openPaths = ProtectedTCCDatabasePlan.openDatabasePaths(fromLsofOutput: lsofOutput)
                ArmadorLog.output.info("· lsof: tccd has \(openPaths.count) of them open")
            }

            switch ProtectedTCCDatabasePlan.resolve(candidates: candidates, openPaths: openPaths) {
            case .none:
                throw MicrophoneGrantError.databaseMissing(path: legacyDisplay)
            case let .one(path):
                return path
            case let .ambiguous(candidates, open):
                throw MicrophoneGrantError.ambiguousContainerDatabase(candidates: candidates, open: open)
            }
        }

        /// Read one `auth_value` row through `sudo -n sqlite3 -readonly`.
        func readSudo(databasePath: String, statement: String) async throws -> MicrophoneGrantState {
            let arguments = ProtectedTCCDatabasePlan.sqliteArguments(
                databasePath: databasePath,
                statement: statement,
                readOnly: true
            )
            let output = try await runSudo(arguments, display: databasePath, action: "read")
            return try MicrophoneGrantPlan.state(fromReadOutput: output)
        }

        /// Run `sudo <arguments>` for a database: a password refusal becomes
        /// ``MicrophoneGrantError/passwordFreeSudoRequired(command:)``, any other failure
        /// ``MicrophoneGrantError/databaseNotAccessible(path:action:sqliteOutput:)``.
        @discardableResult
        func runSudo(_ arguments: [String], display: String, action: String) async throws -> String {
            do {
                return try await runSudoRaw(arguments, timeout: 30)
            } catch let error as CommandError {
                throw MicrophoneGrantError.databaseNotAccessible(path: display, action: action, sqliteOutput: error.output)
            }
        }

        /// Run `sudo <arguments>` (always `-n` first): a password refusal throws
        /// ``MicrophoneGrantError/passwordFreeSudoRequired(command:)``; other failures rethrow the
        /// `CommandError` for the caller to read.
        @discardableResult
        func runSudoRaw(_ arguments: [String], timeout: TimeInterval) async throws -> String {
            do {
                return try await Shell.run("sudo", arguments, echo: false, stream: false, timeout: timeout)
            } catch let error as CommandError {
                if ProtectedTCCDatabasePlan.isPasswordRefusal(error.output) {
                    throw MicrophoneGrantError.passwordFreeSudoRequired(
                        command: ProtectedTCCDatabasePlan.displayCommand(arguments)
                    )
                }
                throw error
            }
        }

        /// Stop every `tccd` so launchd relaunches it and it reads the row just written: a running
        /// `tccd` may answer from what it loaded before. None running is fine — launchd starts it on demand.
        func restartTCCD() async throws {
            let arguments = ProtectedTCCDatabasePlan.killTCCDArguments
            ArmadorLog.output.info("""
            → \(ProtectedTCCDatabasePlan.displayCommand(arguments)) — so tccd reloads the row it may have cached \
            (launchd relaunches it on demand)
            """)
            do {
                try await runSudoRaw(arguments, timeout: 30)
                ArmadorLog.output.info("✓ tccd stopped; launchd relaunches it on the next request")
            } catch let error as CommandError {
                guard ProtectedTCCDatabasePlan.isNoMatchingProcesses(error.output) else {
                    throw MicrophoneGrantError.tccdRestartFailed(output: error.output)
                }
                ArmadorLog.output.info("· no tccd was running; launchd starts it on the next request")
            }
        }
    }
#endif
