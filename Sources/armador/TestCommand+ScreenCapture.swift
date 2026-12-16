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

    /// The banner's `▶ xcodebuild:` line, then, on a run of the `UITests` plan only, the
    /// `▶ screen capture:` line naming the configuration armador selected.
    func logRouteAndScreenCapture() {
        ArmadorLog.diagnostics.info("▶ xcodebuild: \(route.testSummary)")
        if let capture = UITestCaptureConfiguration.summary(platform: platform, forwarded: xcodebuildArguments) {
            ArmadorLog.diagnostics.info("▶ screen capture: \(capture)")
        }
    }
}
