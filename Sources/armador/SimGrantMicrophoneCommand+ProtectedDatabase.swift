//
//  SimGrantMicrophoneCommand+ProtectedDatabase.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The macOS 27 path of `armador sim-grant-microphone` (TC-123 — a CI experiment the owner authorized,
//  pending Codemagic's image fix). When the legacy per-user database is missing, the command follows it
//  into the `tccd`-owned protected system container the way GitHub's macOS 27 image script does
//  (`configure-tccdb-macos-27.sh`), but ONLY through non-interactive sudo (`sudo -n`), so a host without
//  password-free sudo fails at once with a plain message and nothing changes:
//
//  1. resolve the database: `sudo -n find` at a fixed depth; several → keep the one `sudo -n lsof -c tccd`
//     shows open; anything but exactly one is an error;
//  2. read the microphone row there, and the Accessibility row for THIS executable in the system database;
//  3. dry run: print every `sudo` command `--apply` would run, and stop;
//  4. `--apply`: write each row that is not allowed yet (17 named columns, GitHub's values), read it back,
//     then `sudo -n killall tccd` so launchd relaunches it and it reads the new rows.
//
//  The Accessibility grant is what lets `armador sim-answer-microphone-prompt` press the prompt's button.
//  It names this executable's resolved path, so it covers that command only when it runs from the same
//  binary. Whether `tccd` honours rows written this way — and whether macOS attributes the clicker's
//  Accessibility check to armador or to the CI agent that started it — is unverified until a Codemagic run.
//  Members are internal (not `private`) only because they live in this extension file.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

#if os(macOS)
    extension SimGrantMicrophoneCommand {
        /// The whole macOS 27 path, entered when the legacy database is missing.
        func grantInProtectedContainer(legacyDisplay: String) throws {
            ArmadorLog.output.info("""
            · \(legacyDisplay) does not exist (the macOS 27 layout). Looking in \(ProtectedTCCDatabasePlan.containerBase) \
            through password-free sudo — a CI experiment for TC-123 on TCC's undocumented on-disk layout
            """)
            let userDatabase = try resolveContainerDatabase(legacyDisplay: legacyDisplay)
            ArmadorLog.output.info("· per-user privacy database: \(userDatabase)")

            let microphone = try readSudo(databasePath: userDatabase, statement: MicrophoneGrantPlan.readStatement)
            ArmadorLog.output.info("· \(MicrophoneGrantPlan.client) microphone: \(microphone.summary)")

            let clientPath = currentExecutablePath()
            let systemDatabase = ProtectedTCCDatabasePlan.systemDatabasePath
            let accessibilityRead = TCCAccessStatements.accessibilityReadStatement(clientPath: clientPath)
            let accessibility = try readSudo(databasePath: systemDatabase, statement: accessibilityRead)
            ArmadorLog.output.info("· Accessibility for \(clientPath) in \(systemDatabase): \(accessibility.summary)")

            let now = Date()
            let microphoneWrite = MicrophoneGrantPlan.decision(for: microphone) == .grant
                ? ProtectedTCCDatabasePlan.sqliteArguments(
                    databasePath: userDatabase,
                    statement: TCCAccessStatements.microphoneGrant(now: now),
                    readOnly: false
                )
                : nil
            let accessibilityWrite = MicrophoneGrantPlan.decision(for: accessibility) == .grant
                ? ProtectedTCCDatabasePlan.sqliteArguments(
                    databasePath: systemDatabase,
                    statement: TCCAccessStatements.accessibilityGrant(clientPath: clientPath, now: now),
                    readOnly: false
                )
                : nil

            guard microphoneWrite != nil || accessibilityWrite != nil else {
                ArmadorLog.output.info("✓ both already allowed, nothing to do (tccd left running)")
                return
            }
            guard apply else {
                ArmadorLog.output.info("· dry run, nothing written. With --apply it would run:")
                for arguments in [microphoneWrite, accessibilityWrite].compactMap(\.self) {
                    ArmadorLog.output.info("  \(ProtectedTCCDatabasePlan.displayCommand(arguments))")
                }
                ArmadorLog.output.info("  \(ProtectedTCCDatabasePlan.displayCommand(ProtectedTCCDatabasePlan.killTCCDArguments))")
                ArmadorLog.output.info("  (each write is read back with the same sudo -n sqlite3 -readonly query)")
                return
            }

            if let microphoneWrite {
                ArmadorLog.output.info("→ \(ProtectedTCCDatabasePlan.displayCommand(microphoneWrite))")
                try runSudo(microphoneWrite, display: userDatabase, action: "write to")
                let after = try readSudo(databasePath: userDatabase, statement: MicrophoneGrantPlan.readStatement)
                guard after == .allowed else {
                    throw MicrophoneGrantError.verificationFailed(state: after)
                }
                ArmadorLog.output.info("✓ microphone allowed for \(MicrophoneGrantPlan.client) (read back)")
            }
            if let accessibilityWrite {
                ArmadorLog.output.info("→ \(ProtectedTCCDatabasePlan.displayCommand(accessibilityWrite))")
                try runSudo(accessibilityWrite, display: systemDatabase, action: "write to")
                let after = try readSudo(databasePath: systemDatabase, statement: accessibilityRead)
                guard after == .allowed else {
                    throw MicrophoneGrantError.accessibilityVerificationFailed(clientPath: clientPath, state: after)
                }
                ArmadorLog.output.info("✓ Accessibility allowed for \(clientPath) (read back)")
            }
            try restartTCCD()
        }

        /// Find the per-user database in the container; when several, keep the one `tccd` has open.
        func resolveContainerDatabase(legacyDisplay: String) throws -> String {
            let findOutput: String
            do {
                findOutput = try runSudoRaw(ProtectedTCCDatabasePlan.findArguments, timeout: 60)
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
                    lsofOutput = try runSudoRaw(ProtectedTCCDatabasePlan.lsofArguments, timeout: 60)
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
        func readSudo(databasePath: String, statement: String) throws -> MicrophoneGrantState {
            let arguments = ProtectedTCCDatabasePlan.sqliteArguments(
                databasePath: databasePath,
                statement: statement,
                readOnly: true
            )
            let output = try runSudo(arguments, display: databasePath, action: "read")
            return try MicrophoneGrantPlan.state(fromReadOutput: output)
        }

        /// Run `sudo <arguments>` for a database: a password refusal becomes
        /// ``MicrophoneGrantError/passwordFreeSudoRequired(command:)``, any other failure
        /// ``MicrophoneGrantError/databaseNotAccessible(path:action:sqliteOutput:)``.
        @discardableResult
        func runSudo(_ arguments: [String], display: String, action: String) throws -> String {
            do {
                return try runSudoRaw(arguments, timeout: 30)
            } catch let error as CommandError {
                throw MicrophoneGrantError.databaseNotAccessible(path: display, action: action, sqliteOutput: error.output)
            }
        }

        /// Run `sudo <arguments>` (always `-n` first): a password refusal throws
        /// ``MicrophoneGrantError/passwordFreeSudoRequired(command:)``; other failures rethrow the
        /// `CommandError` for the caller to read.
        @discardableResult
        func runSudoRaw(_ arguments: [String], timeout: TimeInterval) throws -> String {
            do {
                return try Shell.run("sudo", arguments, echo: false, stream: false, timeout: timeout)
            } catch let error as CommandError {
                if ProtectedTCCDatabasePlan.isPasswordRefusal(error.output) {
                    throw MicrophoneGrantError.passwordFreeSudoRequired(
                        command: ProtectedTCCDatabasePlan.displayCommand(arguments)
                    )
                }
                throw error
            }
        }

        /// Stop every `tccd` so launchd relaunches it and it reads the rows just written: a running
        /// `tccd` may answer from what it loaded before. None running is fine — launchd starts it on demand.
        func restartTCCD() throws {
            let arguments = ProtectedTCCDatabasePlan.killTCCDArguments
            ArmadorLog.output.info("""
            → \(ProtectedTCCDatabasePlan.displayCommand(arguments)) — so tccd reloads the rows it may have cached \
            (launchd relaunches it on demand)
            """)
            do {
                try runSudoRaw(arguments, timeout: 30)
                ArmadorLog.output.info("✓ tccd stopped; launchd relaunches it on the next request")
            } catch let error as CommandError {
                guard ProtectedTCCDatabasePlan.isNoMatchingProcesses(error.output) else {
                    throw MicrophoneGrantError.tccdRestartFailed(output: error.output)
                }
                ArmadorLog.output.info("· no tccd was running; launchd starts it on the next request")
            }
        }

        /// This process's executable, symlinks resolved — the path TCC sees for a path client
        /// (`.build/release` is a symlink to the architecture's folder).
        func currentExecutablePath() -> String {
            let url = Bundle.main.executableURL ?? URL(fileURLWithPath: CommandLine.arguments[0])
            return url.resolvingSymlinksInPath().path
        }
    }
#endif
