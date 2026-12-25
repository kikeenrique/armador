//
//  UITestCaptureConfiguration.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The `UITests.xctestplan` configuration a run selects, which decides whether XCTest's automatic
/// screen capture runs.
///
/// On a simulator the capture shows only the simulator's screen, and its video of a failed test is
/// kept for triage. On macOS it records the whole desktop of the Mac running the tests, so a macOS
/// run must never capture (`reference/gotchas.md` § *On macOS, XCTest's automatic screen capture
/// records the whole desktop*). xcodebuild has no flag that switches the capture per run, and a plan
/// with two configurations runs every test once per configuration, so armador selects exactly one
/// with `-only-test-configuration` on every run of the plan (`specs/testing-strategy.md`
/// § *UI-test lane*).
public enum UITestCaptureConfiguration: String, CaseIterable, Sendable {
    /// The plan's default options: the capture runs and is kept for a failed test.
    case screenCapture = "ScreenCapture"
    /// `uiTestingScreenshotsLifetime: keepNever`: no automatic screen capture is kept.
    case noScreenCapture = "NoScreenCapture"

    /// The plan whose runs select a configuration.
    public static let plan = TestKind.ui.directory

    /// The configuration option that turns the capture off, and the value that does. Not
    /// `systemAttachmentLifetime`, the scheme's name for the same setting, which a plan ignores.
    public static let lifetimeKey = "uiTestingScreenshotsLifetime"
    /// The ``lifetimeKey`` value that keeps no capture.
    public static let keepNever = "keepNever"

    /// The `Showcase.xctestplan` configuration of the Mac, which captures nothing either.
    public static let macShowcaseConfiguration = ShowcaseCanvas.macOS.testPlanConfiguration

    /// The configuration of `platform`. A switch with no `default:`, so a new platform is a compile
    /// error until its capture is decided.
    public static func configuration(for platform: Platform) -> Self {
        switch platform {
        case .iOS,
             .visionOS,
             .watchOS,
             .tvOS:
            .screenCapture
        case .macOS:
            .noScreenCapture
        }
    }

    /// The xcodebuild arguments a run forwards: `forwarded` unchanged, followed by
    /// `-only-test-configuration <name>` when they name the `UITests` plan. The flag is added in every
    /// build mode; ``refusal(platform:runsTests:arguments:)`` has already refused a caller's own.
    public static func arguments(platform: Platform, forwarded: [String]) -> [String] {
        guard TestInvocation.testPlan(in: forwarded) == plan else {
            return forwarded
        }
        return forwarded + ["-only-test-configuration", configuration(for: platform).rawValue]
    }

    /// The banner line for a run's capture, or nil when the run is not of the `UITests` plan.
    public static func summary(platform: Platform, forwarded: [String]) -> String? {
        guard TestInvocation.testPlan(in: forwarded) == plan else {
            return nil
        }
        let configuration = configuration(for: platform)
        let capture = switch configuration {
        case .screenCapture:
            "kept for failed tests"
        case .noScreenCapture:
            "off"
        }
        return "\(plan) configuration \(configuration.rawValue) — automatic screen capture \(capture)"
    }

    /// Why a run must not start, or nil when it may:
    /// - a caller's own `-only-test-configuration` or `-skip-test-configuration` on the `UITests` plan,
    ///   since armador owns that choice and a typed one could record the Mac's desktop;
    /// - a macOS UI run outside the `UITests` and `Showcase` plans, whose configurations are the only
    ///   place the capture is switched off;
    /// - a macOS `Showcase` run that does not select only that plan's Mac configuration.
    ///
    /// - Parameters:
    ///   - platform: The platform under test.
    ///   - runsTests: Whether the build mode runs tests; a build-for-testing run captures nothing.
    ///   - arguments: The xcodebuild arguments the caller forwarded.
    public static func refusal(platform: Platform, runsTests: Bool, arguments: [String]) -> String? {
        let testPlan = TestInvocation.testPlan(in: arguments)
        let selections = configurationSelections(in: arguments)
        if testPlan == plan, !selections.isEmpty {
            return "the \(plan) plan's configuration is armador's choice, by platform "
                + "(\(configuration(for: platform).rawValue) here): drop \(selections.joined(separator: " "))"
        }
        guard MacUITestPreflight.applies(platform: platform, runsTests: runsTests, arguments: arguments) else {
            return nil
        }
        if testPlan == ShowcaseFlowInvocation.testPlan {
            guard selections == ["-only-test-configuration", macShowcaseConfiguration] else {
                return "a macOS \(ShowcaseFlowInvocation.testPlan) run selects only "
                    + "-only-test-configuration \(macShowcaseConfiguration), the configuration that captures nothing"
            }
            return nil
        }
        guard testPlan == plan else {
            return "a macOS UI run goes through -testPlan \(plan) (or \(ShowcaseFlowInvocation.testPlan)): "
                + "without a plan configuration XCTest's screen capture would record this Mac's desktop"
        }
        return nil
    }

    /// Why a run of the `UITests` plan must not start because the plan file lacks the configuration
    /// ``arguments(platform:forwarded:)`` selects, or nil: xcodebuild would otherwise fail on the unknown
    /// configuration only after the device was created and booted.
    ///
    /// - Parameters:
    ///   - platform: The platform under test.
    ///   - arguments: The xcodebuild arguments the caller forwarded.
    ///   - planFile: The run's plan file as read, or nil when it could not be located or parsed; then
    ///     xcodebuild remains the judge.
    public static func missingConfigurationRefusal(platform: Platform,
                                                   arguments: [String],
                                                   planFile: TestPlanFile?) -> String? {
        guard TestInvocation.testPlan(in: arguments) == plan, let planFile else {
            return nil
        }
        let wanted = configuration(for: platform).rawValue
        guard !planFile.configurations.contains(where: { $0.name == wanted }) else {
            return nil
        }
        return "\(planFile.name).xctestplan has no \(wanted) configuration, which armador test \(platform.rawValue) "
            + "selects on every run of the plan; nothing was created or booted. Add it as armador's conventions "
            + "page says (app-conventions § 4.3) and run armador check-test-plans"
    }

    /// Every configuration flag in `arguments`, each with its value when one follows it. Apple's
    /// article spells the flags with two dashes and `xcodebuild -help` with one, so both count.
    static func configurationSelections(in arguments: [String]) -> [String] {
        let flags: Set = [
            "-only-test-configuration",
            "-skip-test-configuration",
            "--only-test-configuration",
            "--skip-test-configuration"
        ]
        var selections: [String] = []
        for (index, argument) in arguments.enumerated() where flags.contains(argument) {
            selections.append(argument)
            if index + 1 < arguments.count {
                selections.append(arguments[index + 1])
            }
        }
        return selections
    }
}
