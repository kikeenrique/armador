//
//  UITestCaptureConfigurationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import ReleaseCore
import Testing

@Suite("UITestCaptureConfiguration")
struct UITestCaptureConfigurationTests {
    // MARK: - The configuration of each platform

    @Test("macOS selects the configuration that captures nothing; the simulators keep the capture",
          arguments: Platform.allCases)
    func configurationPerPlatform(platform: Platform) {
        // Given/When: the configuration armador selects for the platform.
        let configuration = UITestCaptureConfiguration.configuration(for: platform)

        // Then: only the Mac, whose capture would record its whole desktop, turns it off.
        let expected: UITestCaptureConfiguration = platform == .macOS ? .noScreenCapture : .screenCapture
        #expect(configuration == expected, "\(platform) selects \(configuration.rawValue)")
    }

    @Test("the configuration names are the ones the UITests plan carries")
    func configurationNames() {
        // Given/When/Then: the raw values are the plan's configuration names, read by xcodebuild.
        #expect(UITestCaptureConfiguration.screenCapture.rawValue == "ScreenCapture")
        #expect(UITestCaptureConfiguration.noScreenCapture.rawValue == "NoScreenCapture")
        #expect(UITestCaptureConfiguration.plan == "UITests")
    }

    // MARK: - The forwarded arguments

    @Test("a run of the UITests plan always gains -only-test-configuration, scoped or not",
          arguments: Platform.allCases)
    func uiTestsPlanGainsConfiguration(platform: Platform) {
        // Given: the lane's line, whole and narrowed to one test, as test-parts and the lanes forward it.
        let whole = ["-testPlan", "UITests"]
        let narrowed = ["-testPlan", "UITests", "-only-testing:ApplicationUITests/AppLaunchUITests"]

        // When: armador adds its selection.
        let wholeArguments = UITestCaptureConfiguration.arguments(platform: platform, forwarded: whole)
        let narrowedArguments = UITestCaptureConfiguration.arguments(platform: platform, forwarded: narrowed)

        // Then: the caller's arguments come first, unchanged, then the one configuration of the platform.
        let name = UITestCaptureConfiguration.configuration(for: platform).rawValue
        #expect(wholeArguments == whole + ["-only-test-configuration", name])
        #expect(narrowedArguments == narrowed + ["-only-test-configuration", name])
    }

    @Test("a run of the OnRequest plan is handled as the UITests plan's: selected, guarded and refused alike")
    func onRequestPlan() throws {
        // Given: the plan's line on the Mac, alone and with a typed configuration, and the plan file Xcode
        // writes by default.
        let line = ["-testPlan", "OnRequest"]
        let typed = line + ["-only-test-configuration", "ScreenCapture"]
        let planFile = try TestPlanFixtures.plan("OnRequest", entries: [TestPlanFixtures.entry("ApplicationUITests")])

        // When: each reader of a UI plan sees it.
        let forwarded = UITestCaptureConfiguration.arguments(platform: .macOS, forwarded: line)
        let typedRefusal = UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: typed)
        let missing = UITestCaptureConfiguration.missingConfigurationRefusal(platform: .macOS,
                                                                             arguments: line,
                                                                             planFile: planFile)

        // Then: the Mac's run captures nothing and is checked first, a typed choice is refused, and a plan
        // without the configuration stops before a device boots.
        #expect(forwarded == line + ["-only-test-configuration", "NoScreenCapture"])
        #expect(UITestCaptureConfiguration.summary(platform: .macOS, forwarded: line)
            == "OnRequest configuration NoScreenCapture — automatic screen capture off")
        #expect(MacUITestPreflight.applies(platform: .macOS, runsTests: true, arguments: line))
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: line) == nil)
        #expect(typedRefusal?.hasPrefix("the OnRequest plan's configuration is armador's choice") == true)
        #expect(missing?.hasPrefix("OnRequest.xctestplan has no NoScreenCapture configuration") == true)
    }

    @Test("a run of any other plan, or of no plan, is forwarded unchanged")
    func otherPlansUnchanged() {
        // Given: the other lanes' lines and a bare run.
        let lines = [
            ["-testPlan", "Logic"],
            ["-testPlan", "Snapshot", "-only-testing:FeatureSnapshotTests"],
            ["-testPlan", "Showcase", "-only-test-configuration", "Window"],
            []
        ]

        // When/Then: armador adds nothing to them, on any platform.
        for line in lines {
            for platform in Platform.allCases {
                #expect(UITestCaptureConfiguration.arguments(platform: platform, forwarded: line) == line)
            }
        }
    }

    @Test("the banner line names the configuration of a UITests run, and nothing else")
    func summaryLine() {
        // Given/When: the banner lines of a macOS and an iOS UITests run, and of a Logic run.
        let mac = UITestCaptureConfiguration.summary(platform: .macOS, forwarded: ["-testPlan", "UITests"])
        let iOS = UITestCaptureConfiguration.summary(platform: .iOS, forwarded: ["-testPlan", "UITests"])
        let logic = UITestCaptureConfiguration.summary(platform: .macOS, forwarded: ["-testPlan", "Logic"])

        // Then: each names its configuration; the Logic run prints no line.
        #expect(mac == "UITests configuration NoScreenCapture — automatic screen capture off")
        #expect(iOS == "UITests configuration ScreenCapture — automatic screen capture kept for failed tests")
        #expect(logic == nil)
    }

    // MARK: - What is refused

    @Test("a typed configuration flag on the UITests plan is refused, in either spelling and every mode",
          arguments: ["-only-test-configuration", "-skip-test-configuration", "--only-test-configuration"])
    func typedConfigurationRefused(flag: String) {
        // Given: a caller who chose the plan's configuration themself.
        let arguments = ["-testPlan", "UITests", flag, "ScreenCapture"]

        // When/Then: armador refuses on every platform, whether the run builds or tests.
        for platform in Platform.allCases {
            for runsTests in [true, false] {
                let refusal = UITestCaptureConfiguration.refusal(platform: platform,
                                                                 runsTests: runsTests,
                                                                 arguments: arguments)
                #expect(refusal != nil, "\(platform), runsTests \(runsTests)")
            }
        }
    }

    @Test("the typed-configuration refusal names the platform's configuration and what to drop")
    func typedConfigurationRefusalLine() {
        // Given: a macOS line that chose the capturing configuration.
        let arguments = ["-testPlan", "UITests", "-only-test-configuration", "ScreenCapture"]

        // When: armador checks it.
        let refusal = UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: arguments)

        // Then: the line names armador's choice and the flag with its value.
        #expect(refusal == "the UITests plan's configuration is armador's choice, by platform "
            + "(NoScreenCapture here): drop -only-test-configuration ScreenCapture")
    }

    @Test("a macOS UI run outside the UITests and Showcase plans is refused")
    func macUIRunWithoutPlanRefused() {
        // Given: a module scheme's run scoped to a UI-test target, which no plan configuration covers.
        let arguments = ["-only-testing:ApplicationUITests/AppLaunchUITests"]

        // When/Then: refused on macOS, where it would capture the desktop; allowed on a simulator and
        // when it only builds.
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: arguments)
            == "a macOS UI run goes through -testPlan UITests (or OnRequest, Showcase): "
            + "without a plan configuration XCTest's screen capture would record this Mac's desktop")
        #expect(UITestCaptureConfiguration.refusal(platform: .iOS, runsTests: true, arguments: arguments) == nil)
        #expect(UITestCaptureConfiguration.refusal(platform: .watchOS, runsTests: true, arguments: arguments) == nil)
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: false, arguments: arguments) == nil)
    }

    @Test("a macOS Showcase run must select the Window configuration alone")
    func macShowcaseRun() {
        // Given: armador showcase's macOS line, and the same line with another configuration or none.
        let flow = "-only-testing:\(ShowcaseFlowInvocation.flow)"
        let window = ["-testPlan", "Showcase", "-only-test-configuration", "Window", flow]
        let portrait = ["-testPlan", "Showcase", "-only-test-configuration", "Portrait", flow]
        let unselected = ["-testPlan", "Showcase", flow]

        // When/Then: only the Window line may run on the Mac; a simulator's Portrait line is untouched.
        #expect(UITestCaptureConfiguration.macShowcaseConfiguration == "Window")
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: window) == nil)
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: portrait)
            == "a macOS Showcase run selects only -only-test-configuration Window, the configuration that captures nothing")
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: unselected) != nil)
        #expect(UITestCaptureConfiguration.refusal(platform: .iOS, runsTests: true, arguments: portrait) == nil)
    }

    @Test("armador showcase's own macOS line is never refused")
    func showcaseInvocationAllowed() {
        // Given: the line armador showcase builds for the Mac's canvas.
        let arguments = ShowcaseFlowInvocation.testArguments(for: .macOS, route: .testDefault)

        // When/Then: it selects Window alone, so it passes.
        #expect(UITestCaptureConfiguration.refusal(platform: .macOS, runsTests: true, arguments: arguments) == nil)
    }

    @Test("the lanes' own lines are never refused", arguments: Platform.allCases)
    func laneLinesAllowed(platform: Platform) {
        // Given: the UITests lane's line and two non-UI lanes' lines.
        let lines = [["-testPlan", "UITests"], ["-testPlan", "Logic"], ["-testPlan", "Snapshot"]]

        // When/Then: none is refused, in either a building or a testing mode.
        for line in lines {
            for runsTests in [true, false] {
                #expect(UITestCaptureConfiguration.refusal(platform: platform, runsTests: runsTests, arguments: line) == nil)
            }
        }
    }
}
