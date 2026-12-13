//
//  TestPlanCheckShowcaseTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The Showcase rule of `armador check-test-plans`: only the Showcase plan passes the capture switch,
/// it lists the flow's target alone, and its configurations are the canvases'.
@Suite("TestPlanCheck — the Showcase plan")
struct TestPlanCheckShowcaseTests {
    private typealias Fixtures = TestPlanFixtures

    private func showcase(entries: [[String: Any]] = [TestPlanFixtures.entry("ApplicationUITests")],
                          arguments: [String] = [TestPlanCheck.showcaseSwitch],
                          configurations: [[String: Any]] = TestPlanFixtures.showcaseConfigurations) throws -> TestPlanFile {
        try Fixtures.plan("Showcase",
                          entries: entries,
                          options: Fixtures.options(arguments: arguments),
                          configurations: configurations)
    }

    @Test("the flow's target is the target half of the showcase flow armador runs")
    func targetFromTheFlow() {
        // Given/When/Then: the target derives from `ShowcaseFlowInvocation.flow`.
        #expect(TestPlanCheck.showcaseTarget == "ApplicationUITests")
    }

    @Test("a Showcase plan with the switch, the flow's target and the canvases' configurations passes")
    func passes() throws {
        // Given: the passing Showcase plan and a UITests plan without the switch.
        let others = try [Fixtures.plan("UITests", entries: [Fixtures.entry("ApplicationUITests")])]

        // When: the rule runs.
        let problems = try TestPlanCheck.showcaseProblems(showcase: showcase(), otherPlans: others)

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("another target list, other arguments, and another plan passing the switch are each reported")
    func planFailures() throws {
        // Given: a Showcase plan with an extra target and no switch, and a UITests plan that passes it.
        let showcase = try showcase(entries: [Fixtures.entry("ApplicationUITests"), Fixtures.entry("FeatureTests")],
                                    arguments: [])
        let ui = try Fixtures.plan("UITests",
                                   entries: [Fixtures.entry("ApplicationUITests")],
                                   options: Fixtures.options(arguments: [TestPlanCheck.showcaseSwitch]))

        // When: the rule runs.
        let problems = TestPlanCheck.showcaseProblems(showcase: showcase, otherPlans: [ui])

        // Then: each is named.
        #expect(problems == [
            "the Showcase plan lists [\"ApplicationUITests\", \"FeatureTests\"], not just ApplicationUITests",
            "the Showcase plan passes [], not [-showcaseCaptures YES]",
            "UITests.xctestplan passes the showcase switch — the lane would photograph"
        ])
    }

    @Test("an orientation without the switch, a Window with arguments and a missing canvas are each reported")
    func configurationFailures() throws {
        // Given: Portrait without the switch, Window passing one argument, Landscape gone.
        let configurations = [
            Fixtures.configuration("Portrait", options: ["commandLineArgumentEntries": [
                ["argument": "-showcaseOrientation portrait"]
            ]]),
            Fixtures.configuration("Window", options: ["commandLineArgumentEntries": [["argument": "-x"]]])
        ]

        // When: the rule runs.
        let problems = try TestPlanCheck.showcaseProblems(showcase: showcase(configurations: configurations),
                                                          otherPlans: [])

        // Then: each is named.
        #expect(problems == [
            "the Showcase plan's Portrait configuration passes [\"-showcaseOrientation portrait\"], not "
                + "[\"-showcaseCaptures YES\", \"-showcaseOrientation portrait\"]",
            "the Showcase plan's Window configuration passes [\"-x\"] — it must pass no argument of its own",
            "the Showcase plan's configurations are [\"Portrait\", \"Window\"], not [\"Landscape\", \"Portrait\", "
                + "\"Window\"] — every configuration is some canvas's, and every canvas's exists"
        ])
    }
}
