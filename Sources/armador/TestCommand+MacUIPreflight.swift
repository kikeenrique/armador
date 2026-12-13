//
//  TestCommand+MacUIPreflight.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The macOS UI preflight and the display assertion held through the run (`MacUITestPreflight`;
//  specs/build-and-commands.md § Tests, *The macOS UI preflight*). Internal rather than private only
//  because it lives in its own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// EX_TEMPFAIL from sysexits(3): the Mac's state, not the command line or the code, failed, and the
    /// same command succeeds once the Mac is unlocked and awake.
    static let preflightExitCode: Int32 = 75

    /// The run's build mode (``resolvedBuildMode(root:)``), after ``macUIPreflight(mode:)`` has passed it,
    /// with the display assertion the caller releases when the run ends.
    func preflightedBuildMode(root: URL) throws -> (TestBuildMode, DisplaySleepAssertion?) {
        let mode = resolvedBuildMode(root: root)
        return try (mode, macUIPreflight(mode: mode))
    }

    /// For a macOS UI run: checks the console, the screen lock and the displays, stops the run with
    /// ``preflightExitCode`` when one fails, and otherwise takes the display assertion the caller
    /// releases when the run ends. Any other run does nothing and returns `nil`.
    ///
    /// - Parameter mode: The run's build mode; a build-for-testing run drives no app.
    func macUIPreflight(mode: TestBuildMode) throws -> DisplaySleepAssertion? {
        guard MacUITestPreflight.applies(platform: platform, runsTests: mode.runsTests, arguments: xcodebuildArguments),
              let conditions = MacUITestConditionsReader.read() else {
            return nil
        }
        let verdict = MacUITestPreflight.verdict(for: conditions)
        guard verdict.proceeds else {
            ArmadorLog.diagnostics.error("❌ \(verdict.line)")
            throw ExitCode(Self.preflightExitCode)
        }
        ArmadorLog.diagnostics.log(level: verdict.isWarning ? .warning : .info,
                                   "\(verdict.isWarning ? "⚠︎" : "▶") \(verdict.line)")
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
