//
//  TestPreflightCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// `armador test-preflight` — whether `armador test` would start a macOS UI run on this Mac now, asked
/// without starting one: the same check (``MacUIPreflightCheck``), with the same lines and the same exit
/// status on a refusal (specs/build-and-commands.md § Tests, *The macOS UI preflight*).
struct TestPreflightCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-preflight",
        abstract: "Say whether this Mac can host a macOS UI test run now; builds and runs nothing.",
        discussion: """
        Checks what armador test checks before a macOS UI run: the console user, the screen lock, the \
        displays and the UI-test runners an earlier run of this checkout left running. Exits 0 when a \
        run would start, with a warning or not, and 75 when it would be refused. It also warns when the \
        main display's scale is 1 or unknown, on which a macOS Snapshot run goes on with a warning; that \
        does not change the exit status.
        """
    )

    func run() async throws {
        // Before the UI check, whose refusal throws and would leave this unsaid.
        if let conditions = MacUITestConditionsReader.read(),
           let notice = MacSnapshotPreflight.standaloneNotice(for: conditions) {
            ArmadorLog.diagnostics.warning("⚠︎ \(notice)")
        }
        let check = MacUIPreflightCheck(root: ReleaseLayout.fromEnvironment().root, startsRun: false)
        if try await check.run() == nil {
            ArmadorLog.diagnostics.warning("⚠︎ \(MacUITestPreflight.nothingReadLine)")
        }
    }
}
