//
//  PlanTargetSelectionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// Which of the plan's targets a run without building selects, and how the flags armador adds meet the
/// readers of a typed `-only-testing:`.
@Suite("PlanTargetSelection")
struct PlanTargetSelectionTests {
    private static let products = URL(fileURLWithPath: "/repo/build/UITests.xctestproducts")
    private static let withoutBuilding = TestBuildMode.testWithoutBuilding(products: products)
    private static let planArguments = ["-testPlan", "UITests"]
    /// A plan with one UI-test target per platform, as an app with a watch app and a Mac app has.
    private static let threeTargets = ["ExampleUITests", "ExampleWatchUITests", "ExampleHostUITests"]
    private static let threePlatforms: [String: Set<String>] = [
        "ExampleUITests": ["ios"],
        "ExampleWatchUITests": ["watchos"],
        "ExampleHostUITests": ["macos"]
    ]

    /// The decision for the three-target plan, read from a plan file's JSON; each input replaceable.
    private func decide(mode: TestBuildMode = withoutBuilding,
                        arguments: [String] = planArguments,
                        planTargets: [String] = threeTargets,
                        targetPlatforms: [String: Set<String>] = threePlatforms,
                        platform: Platform = .watchOS) throws -> PlanTargetSelection {
        let entries = planTargets.map { TestPlanFixtures.entry($0) }
        return try PlanTargetSelection.decide(mode: mode,
                                              arguments: arguments,
                                              planFile: TestPlanFixtures.plan("UITests", entries: entries),
                                              targetPlatforms: targetPlatforms,
                                              platform: platform)
    }

    // MARK: - Narrowed

    @Test("a plan with one target per platform is narrowed to the run's platform, and the line says so", arguments: [
        (Platform.iOS, "ExampleUITests", "ExampleWatchUITests, ExampleHostUITests"),
        (Platform.watchOS, "ExampleWatchUITests", "ExampleUITests, ExampleHostUITests"),
        (Platform.macOS, "ExampleHostUITests", "ExampleUITests, ExampleWatchUITests")
    ])
    func oneTargetPerPlatform(platform: Platform, selected: String, leftOut: String) throws {
        // Given: a run without building of the three-target plan, with no selector typed.
        // When: the selection is decided for the platform.
        let selection = try decide(platform: platform)

        // Then: only that platform's target is selected, and the line names the other two and why.
        #expect(selection == .narrowed(
            arguments: ["-only-testing:\(selected)"],
            line: "▶ test targets: \(selected) of the UITests plan; "
                + "left out: \(leftOut) (not built for \(platform.rawValue))"
        ))
    }

    @Test("every target built for the platform is selected, in plan order")
    func severalTargetsOfThePlatform() throws {
        // Given: a plan with two iOS targets, one of them also built for the Mac, around a watch target.
        let platforms: [String: Set<String>] = ["A": ["ios", "macos"], "W": ["watchos"], "B": ["ios"]]

        // When: it is decided for iOS.
        let selection = try decide(planTargets: ["A", "W", "B"], targetPlatforms: platforms, platform: .iOS)

        // Then: both iOS targets get a selector.
        #expect(selection == .narrowed(
            arguments: ["-only-testing:A", "-only-testing:B"],
            line: "▶ test targets: A, B of the UITests plan; left out: W (not built for ios)"
        ))
    }

    // MARK: - Unchanged

    @Test("a typed -only-testing stands, in every spelling", arguments: [
        ["-only-testing:ExampleUITests"],
        ["-only-testing", "ExampleUITests/LaunchTests"],
        ["--only-testing:ExampleUITests"]
    ])
    func typedSelectorStands(selector: [String]) throws {
        // Given/When/Then: the caller's selection is left alone, even one of another platform's target.
        #expect(try decide(arguments: Self.planArguments + selector) == .unchanged)
    }

    @Test("a typed -skip-testing is no selection, so the run is still narrowed")
    func typedSkipIsNoSelection() throws {
        // Given: a caller who skips one class of the watch target.
        let arguments = Self.planArguments + ["-skip-testing:ExampleWatchUITests/SlowTests"]

        // When/Then: the watch target is selected.
        guard case let .narrowed(added, _) = try decide(arguments: arguments) else {
            Issue.record("the run was not narrowed")
            return
        }
        #expect(added == ["-only-testing:ExampleWatchUITests"])
    }

    @Test("a run that builds is unchanged", arguments: [
        TestBuildMode.buildAndTest,
        TestBuildMode.buildForTesting(products: products)
    ])
    func buildingRunIsUnchanged(mode: TestBuildMode) throws {
        // Given/When/Then: the same plan and platform, in a mode that builds.
        #expect(try decide(mode: mode) == .unchanged)
    }

    @Test("without a plan, or with a plan file that was not read, the run is unchanged")
    func noPlanIsUnchanged() throws {
        // Given/When/Then: no `-testPlan`; then a plan named whose file was not read.
        #expect(try decide(arguments: []) == .unchanged)
        #expect(PlanTargetSelection.decide(mode: Self.withoutBuilding,
                                           arguments: Self.planArguments,
                                           planFile: nil,
                                           targetPlatforms: Self.threePlatforms,
                                           platform: .watchOS) == .unchanged)
    }

    @Test("a plan whose every target is built for the platform is unchanged; so is one with no target")
    func nothingToNarrow() throws {
        // Given: two targets that both build for iOS, among other platforms.
        let platforms: [String: Set<String>] = ["A": ["ios", "macos"], "B": ["ios"]]

        // When/Then: the command line stays as it is.
        #expect(try decide(planTargets: ["A", "B"], targetPlatforms: platforms, platform: .iOS) == .unchanged)
        #expect(try decide(planTargets: []) == .unchanged)
    }

    // MARK: - Undecided and impossible

    @Test("a plan target missing from the facts leaves the whole run unnarrowed, with a warning naming it")
    func unknownTargetWarns() throws {
        // Given: facts that lack the Mac target.
        let platforms = Self.threePlatforms.filter { $0.key != "ExampleHostUITests" }

        // When: the watch run is decided.
        let selection = try decide(targetPlatforms: platforms)

        // Then: nothing is added, though the watch target is known.
        #expect(selection == .undecided(
            warning: "⚠︎ test targets: the gathered facts have no ExampleHostUITests, which the UITests plan lists, "
                + "so the run is not narrowed to the targets built for watchos"
        ))
    }

    @Test("a plan with no target built for the platform stops, naming each target's platforms")
    func noTargetOfThePlatformStops() throws {
        // Given: a target of two platforms and one armador knows no platform for.
        let platforms: [String: Set<String>] = ["A": ["macos", "ios"], "B": []]

        // When: a tvOS run is decided.
        let selection = try decide(planTargets: ["A", "B"], targetPlatforms: platforms, platform: .tvOS)

        // Then: the message names the plan, the platform and both targets.
        #expect(selection == .impossible(
            message: "no test target of the UITests plan is built for tvos: A (ios, macos), B (no platform). "
                + "The run could only fail to install their test runners; nothing was run"
        ))
    }

    // MARK: - The facts

    @Test("the platforms come from the gathered targets of every project, one name counted together")
    func platformsFromFacts() {
        // Given: two projects, with a target name they share.
        func project(_ name: String, _ targets: [GatheredTarget]) -> GatheredProject {
            GatheredProject(name: name, path: name, targets: targets)
        }
        let facts = GatheredFacts(armadorVersion: "1.0.0",
                                  stamp: GeneratedFactsStamp(contents: [:], miseSide: []),
                                  tuistDirectory: "",
                                  workspaceName: "Example",
                                  workspaceSchemes: [],
                                  projects: [
                                      project("One", [
                                          GatheredTarget(name: "UI", product: "ui_tests", destinations: ["iPhone", "iPad"]),
                                          GatheredTarget(name: "Watch", product: "ui_tests", destinations: ["appleWatch"])
                                      ]),
                                      project("Two", [
                                          GatheredTarget(name: "UI", product: "ui_tests", destinations: ["mac"])
                                      ])
                                  ],
                                  organizationName: nil,
                                  fileHeaderTemplate: nil,
                                  fileHeaderTemplateFile: nil,
                                  compatibleXcodeVersions: nil,
                                  defaultScheme: "Example",
                                  tasks: [],
                                  taskFiles: [])

        // When/Then: each name maps to all its platforms.
        #expect(PlanTargetSelection.targetPlatforms(facts: facts) == ["UI": ["ios", "macos"], "Watch": ["watchos"]])
    }

    // MARK: - The readers of a typed -only-testing

    @Test("the added flags read as typed ones: the 0-test tripwire, the selector coverage, the Mac preflight")
    func addedFlagsReadAsTyped() throws {
        // Given: the three-target plan's macOS run, narrowed.
        guard case let .narrowed(added, _) = try decide(platform: .macOS) else {
            Issue.record("the run was not narrowed")
            return
        }
        let arguments = Self.planArguments + added

        // When: the invocation is built from the caller's arguments with the added ones, as a typed line is.
        let invocation = TestInvocation(
            scheme: "Example-Tests",
            destination: "platform=macOS",
            workspace: URL(fileURLWithPath: "/repo/Example.xcworkspace"),
            resultBundle: URL(fileURLWithPath: "/repo/build/TestResults.xcresult"),
            parallel: false,
            workers: nil,
            extraArguments: UITestCaptureConfiguration.arguments(platform: .macOS, forwarded: arguments),
            mode: Self.withoutBuilding
        )

        // Then: xcodebuild gets the plan, the selector and the capture configuration, in that order.
        #expect(invocation.xcodebuildArguments.suffix(5) == [
            "-testPlan", "UITests", "-only-testing:ExampleHostUITests", "-only-test-configuration", "NoScreenCapture"
        ])
        // Each reader of a typed selector sees the added one, and the run stays a macOS UI run.
        #expect(invocation.scopesWithOnlyTesting)
        #expect(OnlyTestingCoverage.selectors(in: invocation.extraArguments) == ["ExampleHostUITests"])
        #expect(MacUITestPreflight.applies(platform: .macOS, runsTests: true, arguments: arguments))
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: arguments) == nil)
    }
}
