//
//  TestCommand+MacUIPreflight.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The macOS UI preflight with the display assertion held through the run (`MacUITestPreflight`), and the
//  macOS Snapshot preflight (`MacSnapshotPreflight`); specs/build-and-commands.md § Tests. Internal
//  rather than private only because they live in their own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// The run's build mode (``resolvedBuildMode(root:)``), after
    /// ``stopOnMissingCaptureConfiguration(planFile:)``, ``macSnapshotPreflight(mode:)`` and
    /// ``macUIPreflight(mode:root:)`` have passed it, with the display assertion the caller releases when
    /// the run ends.
    func preflightedBuildMode(root: URL, planFile: TestPlanFile?) async throws -> (TestBuildMode, DisplaySleepAssertion?) {
        try stopOnMissingCaptureConfiguration(planFile: planFile)
        let mode = resolvedBuildMode(root: root)
        try macSnapshotPreflight(mode: mode)
        return try await (mode, macUIPreflight(mode: mode, root: root))
    }

    /// For a macOS snapshot run, recording or verifying: stops it when the main display's scale is 1, and
    /// otherwise prints the ready or warning line (`MacSnapshotPreflight`). Any other run, and a platform
    /// where no conditions are read, does nothing.
    func macSnapshotPreflight(mode: TestBuildMode) throws {
        guard MacSnapshotPreflight.applies(platform: platform, runsTests: mode.runsTests, arguments: xcodebuildArguments),
              let conditions = MacUITestConditionsReader.read() else {
            return
        }
        let verdict = MacSnapshotPreflight.verdict(for: conditions)
        guard verdict.proceeds else {
            ArmadorLog.diagnostics.error("❌ \(verdict.line)")
            throw ExitCode(MacUITestPreflight.exitCode(for: [verdict]))
        }
        ArmadorLog.diagnostics.log(level: verdict.isWarning ? .warning : .info,
                                   "\(verdict.isWarning ? "⚠︎" : "▶") \(verdict.line)")
    }

    /// For a macOS UI run: runs ``MacUIPreflightCheck``, which stops the run when it refuses, and
    /// otherwise takes the display assertion the caller releases when the run ends. Any other run does
    /// nothing and returns `nil`.
    ///
    /// - Parameters:
    ///   - mode: The run's build mode; a build-for-testing run drives no app.
    ///   - root: The checkout, whose left-over runners are looked for.
    func macUIPreflight(mode: TestBuildMode, root: URL) async throws -> DisplaySleepAssertion? {
        guard MacUITestPreflight.applies(platform: platform, runsTests: mode.runsTests, arguments: xcodebuildArguments) else {
            return nil
        }
        guard try await MacUIPreflightCheck(root: root, startsRun: true).run() != nil else {
            return nil
        }
        guard let assertion = DisplaySleepAssertion.take() else {
            ArmadorLog.diagnostics.warning(
                "⚠︎ display: power management refused the display-sleep assertion; the display may sleep mid-run"
            )
            return nil
        }
        ArmadorLog.diagnostics.info(
            "▶ display: kept awake until the run ends (PreventUserIdleDisplaySleep, \(assertion.summary))"
        )
        return assertion
    }

    /// Releases the run's display assertion and says so.
    func releaseDisplayAssertion(_ assertion: DisplaySleepAssertion?) {
        guard let assertion else {
            return
        }
        assertion.release()
        ArmadorLog.diagnostics.info("▶ display: assertion released (\(assertion.summary))")
    }
}
