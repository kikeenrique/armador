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
    /// same command succeeds once the Mac is unlocked and awake and the left-over runners are ended.
    static let preflightExitCode: Int32 = 75

    /// The run's build mode (``resolvedBuildMode(root:)``), after
    /// ``stopOnMissingCaptureConfiguration(planFile:)`` and ``macUIPreflight(mode:root:)`` have passed it,
    /// with the display assertion the caller releases when the run ends.
    func preflightedBuildMode(root: URL, planFile: TestPlanFile?) async throws -> (TestBuildMode, DisplaySleepAssertion?) {
        try stopOnMissingCaptureConfiguration(planFile: planFile)
        let mode = resolvedBuildMode(root: root)
        return try await (mode, macUIPreflight(mode: mode, root: root))
    }

    /// For a macOS UI run: checks the console, the screen lock, the displays and the UI-test runners an
    /// earlier run of this checkout left running, stops the run with ``preflightExitCode`` when one
    /// fails, and otherwise takes the display assertion the caller releases when the run ends. Any other
    /// run does nothing and returns `nil`.
    ///
    /// - Parameters:
    ///   - mode: The run's build mode; a build-for-testing run drives no app.
    ///   - root: The checkout, whose left-over runners are looked for.
    func macUIPreflight(mode: TestBuildMode, root: URL) async throws -> DisplaySleepAssertion? {
        guard MacUITestPreflight.applies(platform: platform, runsTests: mode.runsTests, arguments: xcodebuildArguments) else {
            return nil
        }
        // Only listed and named here: ending processes stays `armador test-cleanup`'s, an explicit command.
        let leftoverVerdict = await leftoverRunnersVerdict(root: root)
        let verdict = MacUITestConditionsReader.read().map(MacUITestPreflight.verdict(for:))
        let blocked = [verdict, leftoverVerdict].compactMap(\.self).filter { !$0.proceeds }
        guard blocked.isEmpty else {
            for stop in blocked {
                ArmadorLog.diagnostics.error("❌ \(stop.line)")
            }
            throw ExitCode(Self.preflightExitCode)
        }
        guard let verdict else {
            return nil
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

    /// The stop for the UI-test runners an earlier run of the checkout at `root` left running, or `nil`
    /// when there is none. A process list that cannot be read is a warning, never a stop.
    func leftoverRunnersVerdict(root: URL) async -> MacUITestPreflightVerdict? {
        let listing = LeftoverTestProcessListing(root: root.standardizedFileURL.path)
        let table: [ProcessTableEntry]
        do {
            table = try await LeftoverTestProcessListing.processTable()
        } catch {
            ArmadorLog.diagnostics.warning(
                "⚠︎ preflight: cannot list processes, so left-over UI-test runners are unknown — \(error)"
            )
            return nil
        }
        return MacUITestPreflight.leftoverVerdict(for: MacUITestPreflight.leftoverRunners(in: listing.plan(table: table)))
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
