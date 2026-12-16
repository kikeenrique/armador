//
//  TestCommand+ScreenCapture.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The `UITests` plan configuration a run selects, which keeps XCTest's automatic screen capture off
//  the Mac's desktop (`UITestCaptureConfiguration`; specs/testing-strategy.md § UI-test lane). Internal
//  rather than private only because they live in their own file.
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

    /// Stops a run of the `UITests` plan whose plan file lacks the configuration armador selects, before
    /// any device is created or booted. The plan is found as `check-test-plans` finds it: where a
    /// generated scheme places it, else in the Tuist folder. When the facts or the plan cannot be read,
    /// or the run reads built test products instead of the workspace, xcodebuild stays the judge.
    func stopOnMissingCaptureConfiguration(root: URL) throws {
        guard !withoutBuilding, TestInvocation.testPlan(in: xcodebuildArguments) == UITestCaptureConfiguration.plan,
              let facts = try? FactsAccess.store().load() else {
            return
        }
        let paths = TuistManifestPaths(facts: facts,
                                       tuistFolder: TuistFolder.helpersFolder(root: root,
                                                                              tuistDirectory: facts.tuistDirectory))
        let name = UITestCaptureConfiguration.plan
        let path = TestPlanLocation.path(of: name, located: TestPlanLocation.paths(facts: facts), paths: paths)
        let planFile = (try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8))
            .flatMap { try? TestPlanFile(name: name, json: $0) }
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
