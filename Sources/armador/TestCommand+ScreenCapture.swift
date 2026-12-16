//
//  TestCommand+ScreenCapture.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The `UITests` plan configuration a run selects, which keeps XCTest's automatic screen capture off
//  the Mac's desktop (`UITestCaptureConfiguration`; specs/testing-strategy.md § UI-test lane), and the
//  one reading of the run's plan that check shares with the device boot. Internal rather than private
//  only because they live in their own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// Refuses, before anything runs, a line whose screen capture armador cannot decide: a typed
    /// configuration flag on the `UITests` plan, or a macOS UI run no capture-free configuration covers.
    func validateScreenCapture() throws {
        let runsTests = resolvedBuildMode(root: ReleaseLayout.fromEnvironment().root).runsTests
        if let refusal = UITestCaptureConfiguration.refusal(platform: platform,
                                                            runsTests: runsTests,
                                                            arguments: xcodebuildArguments) {
            throw ValidationError(refusal)
        }
    }

    /// The plan the run's forwarded `-testPlan` names, read once before the run for both the capture
    /// configuration check and the device boot (``deviceUse(typedOptions:planFile:)``). The plan is found
    /// as `check-test-plans` finds it: where a generated scheme places it, else in the Tuist folder.
    /// Nil when no plan is forwarded, when the facts or the plan cannot be read, or when the run reads
    /// built test products instead of the workspace; xcodebuild then stays the judge.
    func forwardedPlanFile(root: URL) -> TestPlanFile? {
        guard !withoutBuilding, let name = TestInvocation.testPlan(in: xcodebuildArguments),
              let facts = try? FactsAccess.store().load() else {
            return nil
        }
        let paths = TuistManifestPaths(facts: facts,
                                       tuistFolder: TuistFolder.helpersFolder(root: root,
                                                                              tuistDirectory: facts.tuistDirectory))
        let path = TestPlanLocation.path(of: name, located: TestPlanLocation.paths(facts: facts), paths: paths)
        return (try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8))
            .flatMap { try? TestPlanFile(name: name, json: $0) }
    }

    /// Stops a run of the `UITests` plan whose plan file (``forwardedPlanFile(root:)``) lacks the
    /// configuration armador selects, before any device is created or booted. A plan that could not be
    /// read leaves xcodebuild the judge.
    func stopOnMissingCaptureConfiguration(planFile: TestPlanFile?) throws {
        if let refusal = UITestCaptureConfiguration.missingConfigurationRefusal(platform: platform,
                                                                                arguments: xcodebuildArguments,
                                                                                planFile: planFile) {
            ArmadorLog.diagnostics.error("✗ \(refusal)")
            throw ExitCode(64)
        }
    }

    /// The banner's `▶ xcodebuild:` line, then, on a run of the `UITests` plan only, the
    /// `▶ screen capture:` line naming the configuration armador selected.
    func logRouteAndScreenCapture() {
        ArmadorLog.diagnostics.info("▶ xcodebuild: \(route.testSummary)")
        if let capture = UITestCaptureConfiguration.summary(platform: platform, forwarded: xcodebuildArguments) {
            ArmadorLog.diagnostics.info("▶ screen capture: \(capture)")
        }
    }
}
