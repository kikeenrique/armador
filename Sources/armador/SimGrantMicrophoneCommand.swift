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
//  current state and prints what it would run. `--apply` writes and reads the rows back.
//  A database macOS will not let this process open fails the run with the reason — never a silent success.
//
//  Two layouts. Up to macOS 26 the database is at the legacy `~/Library/…` path and is written with a
//  plain `sqlite3` (this file). On macOS 27 that path does not exist: the database lives in a `tccd`-owned
//  protected system container. As a CI experiment the owner authorized for TC-123 (pending Codemagic's
//  image fix), the command then follows it there through password-free sudo, the way GitHub's macOS 27
//  image script does, also grants Accessibility to this executable in the system database (so
//  `sim-answer-microphone-prompt`, which is armador, may press the prompt's button), and restarts `tccd` —
//  `SimGrantMicrophoneCommand+ProtectedDatabase.swift`. That route writes TCC's undocumented on-disk
//  layout; Apple's supported remedy is answering the prompt once in the VM image before it is snapshotted.
//  macOS only; the OS calls sit behind `#if os(macOS)` so the package still compiles on Linux.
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

            switch databaseStatus(databasePath: databasePath) {
            case .present:
                break
            case .missing:
                try grantInProtectedContainer(legacyDisplay: display)
                return
            case let .protected(code):
                let reason = String(cString: strerror(code))
                ArmadorLog.output.info("· \(display) may exist but macOS refuses to show it (\(reason)); trying sqlite3")
            }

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
        /// Check the legacy path with `access(2)` and keep its `errno`: `FileManager.fileExists` answers
        /// `false` for a protected file too, which would hide the difference this check exists for.
        private func databaseStatus(databasePath: String) -> MicrophoneGrantDatabaseStatus {
            let result = access(databasePath, F_OK)
            return MicrophoneGrantDatabaseStatus(accessErrno: result == 0 ? 0 : errno)
        }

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
