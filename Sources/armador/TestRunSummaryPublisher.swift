//
//  TestRunSummaryPublisher.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// The printing half of `TestRunSummaryWriter`: one status line per destination written, then the
/// result bundle's figures (`TestRunConsoleLines`).
///
/// Best-effort: a summary that cannot be written prints one `⚠︎` line and the run exits as it would
/// have.
enum TestRunSummaryPublisher {
    /// Writes the record, its Markdown rendering and the step-summary section, and prints what happened.
    static func publish(_ record: TestRunRecord, to destinations: TestRunSummaryDestinations) {
        for outcome in TestRunSummaryWriter.write(record, to: destinations) {
            ArmadorLog.diagnostics.log(level: outcome.isFailure ? .warning : .info, "\(outcome.line)")
        }
    }

    /// Prints the result bundle's counts and failed tests, the warnings passed tests recorded, then the
    /// runner-relaunch and xcsift disagreement warnings if any.
    static func print(_ console: TestRunConsoleLines) {
        for line in console.lines {
            ArmadorLog.diagnostics.info("\(line)")
        }
        let passedWarnings = console.passedTestWarningLines
        if !passedWarnings.isEmpty {
            ArmadorLog.diagnostics.warning("\(passedWarnings.joined(separator: "\n"))")
        }
        if let relaunch = console.relaunchWarning {
            ArmadorLog.diagnostics.warning("\(relaunch)")
        }
        if let warning = console.disagreementWarning {
            ArmadorLog.diagnostics.warning("\(warning)")
        }
    }
}
