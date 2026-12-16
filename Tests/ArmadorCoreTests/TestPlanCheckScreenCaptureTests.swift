//
//  TestPlanCheckScreenCaptureTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The screen-capture rule of `armador check-test-plans`: the `UITests` plan carries the two
/// configurations `armador test` selects, and the Mac's configurations keep no capture.
@Suite("TestPlanCheck — the screen-capture configurations")
struct TestPlanCheckScreenCaptureTests {
    private typealias Fixtures = TestPlanFixtures

    private func uiTests(configurations: [[String: Any]]) throws -> TestPlanFile {
        try Fixtures.plan("UITests", entries: [Fixtures.entry("ApplicationUITests")], configurations: configurations)
    }

    private func showcase(window: [String: Any]) throws -> TestPlanFile {
        try Fixtures.plan("Showcase",
                          entries: [Fixtures.entry("ApplicationUITests")],
                          options: Fixtures.options(arguments: [TestPlanCheck.showcaseSwitch]),
                          configurations: [Fixtures.configuration("Window", options: window)])
    }

    @Test("the passing plans and absent plans report nothing")
    func passes() throws {
        // Given: the passing UITests and Showcase plans.
        let ui = try uiTests(configurations: Fixtures.uiTestsConfigurations)
        let showcase = try showcase(window: ["uiTestingScreenshotsLifetime": "keepNever"])

        // When/Then: neither plan, nor a repository without them, is reported.
        #expect(TestPlanCheck.screenCaptureProblems(uiTests: ui, showcase: showcase).isEmpty)
        #expect(TestPlanCheck.screenCaptureProblems(uiTests: nil, showcase: nil).isEmpty)
    }

    @Test("a UITests plan with neither configuration names both")
    func missingConfigurations() throws {
        // Given: the plan Xcode writes by default, one configuration under its own name.
        let ui = try uiTests(configurations: [Fixtures.configuration("Configuration 1")])

        // When: the rule runs.
        let problems = TestPlanCheck.screenCaptureProblems(uiTests: ui, showcase: nil)

        // Then: each missing configuration is a line, so the app meets armador's message before xcodebuild's.
        #expect(problems == [
            "UITests.xctestplan has no ScreenCapture configuration — armador test selects it by platform on "
                + "every run of the plan",
            "UITests.xctestplan has no NoScreenCapture configuration — armador test selects it by platform on "
                + "every run of the plan"
        ])
    }

    @Test("a NoScreenCapture without keepNever is reported, also when it spells the scheme's key")
    func noScreenCaptureWithoutKeepNever() throws {
        // Given: the Mac's configuration with the scheme's name for the setting, which a plan ignores.
        let ui = try uiTests(configurations: [
            Fixtures.configuration("ScreenCapture"),
            Fixtures.configuration("NoScreenCapture", options: ["systemAttachmentLifetime": "keepNever"])
        ])

        // When: the rule runs.
        let problems = TestPlanCheck.screenCaptureProblems(uiTests: ui, showcase: nil)

        // Then: the one line says what a macOS run would do.
        #expect(problems == [
            "UITests.xctestplan's NoScreenCapture configuration does not set uiTestingScreenshotsLifetime to "
                + "keepNever — a macOS run would record the Mac's whole desktop"
        ])
    }

    @Test("a Showcase Window configuration that keeps the capture is reported")
    func showcaseWindowCaptures() throws {
        // Given: a Window configuration with no capture option, the default that records.
        let showcase = try showcase(window: [:])

        // When: the rule runs.
        let problems = TestPlanCheck.screenCaptureProblems(uiTests: nil, showcase: showcase)

        // Then: the Mac's showcase canvas is named.
        #expect(problems == [
            "the Showcase plan's Window configuration does not set uiTestingScreenshotsLifetime to keepNever — "
                + "a macOS showcase run would record the Mac's whole desktop"
        ])
    }

    @Test("the whole check reports a UITests plan without the configurations")
    func wholeCheck() {
        // Given: the passing repository whose UITests plan has the default configuration only.
        var plans = Fixtures.passingPlans
        plans["UITests"] = Fixtures.json(entries: [Fixtures.entry("ApplicationUITests")])

        // When: every rule runs.
        let problems = Fixtures.check(plans: plans).problems

        // Then: the screen-capture lines are among them, and nothing else broke.
        #expect(problems.count == 2)
        #expect(problems.allSatisfy { $0.hasPrefix("UITests.xctestplan has no ") })
    }
}
