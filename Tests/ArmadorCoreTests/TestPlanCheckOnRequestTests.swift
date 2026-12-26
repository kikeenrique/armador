//
//  TestPlanCheckOnRequestTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The OnRequest rule of `armador check-test-plans`: UI-test targets only, and a launch argument the UI
/// lane does not pass; and the line for a plan under a name no rule reads.
@Suite("TestPlanCheck — the OnRequest plan and plans of unknown name")
struct TestPlanCheckOnRequestTests {
    private typealias Fixtures = TestPlanFixtures

    /// The problems of an OnRequest plan beside a UITests plan that passes `shared`.
    private func problems(entries: [[String: Any]] = [TestPlanFixtures.entry("ApplicationUITests")],
                          arguments: [String] = [TestPlanFixtures.onRequestArgument],
                          shared: [String] = [],
                          configurations: [[String: Any]] = TestPlanFixtures.uiTestsConfigurations) throws -> [String] {
        let onRequest = try Fixtures.plan("OnRequest",
                                          entries: entries,
                                          options: Fixtures.options(arguments: arguments),
                                          configurations: configurations)
        let uiTests = try Fixtures.plan("UITests",
                                        entries: [Fixtures.entry("ApplicationUITests")],
                                        options: Fixtures.options(arguments: shared))
        return TestPlanCheck.onRequestProblems(onRequest: onRequest, uiTests: uiTests, uiTargets: ["ApplicationUITests"])
    }

    @Test("a plan with UI-test targets and an argument of its own passes, beside one it shares with the UI lane")
    func passes() throws {
        // Given: an argument both plans pass, and the one only OnRequest passes.
        let arguments = ["-uiTesting YES", Fixtures.onRequestArgument]

        // When: the rule runs.
        let problems = try problems(arguments: arguments, shared: ["-uiTesting YES"])

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("a plan with no argument, or only the UI lane's, is reported as that lane again", arguments: [
        [], ["-uiTesting YES"]
    ])
    func noArgumentOfItsOwn(arguments: [String]) throws {
        // Given: a UITests plan that passes one argument, and an OnRequest plan that adds none to it.
        // When: the rule runs.
        let problems = try problems(arguments: arguments, shared: ["-uiTesting YES"])

        // Then: one line says what the run would be.
        #expect(problems == [
            "the OnRequest plan passes no launch argument the UITests plan does not pass — its tests need one to "
                + "skip without, or it is the whole UI lane again"
        ])
    }

    @Test("an argument the plan disables is not passed, so it does not count")
    func disabledArgument() throws {
        // Given: an OnRequest plan whose one argument is unticked in Xcode's editor.
        var options = Fixtures.options()
        options["commandLineArgumentEntries"] = [["argument": Fixtures.onRequestArgument, "enabled": false]]
        let plan = try Fixtures.plan("OnRequest", entries: [Fixtures.entry("ApplicationUITests")], options: options)

        // When: the rule runs.
        let problems = TestPlanCheck.onRequestProblems(onRequest: plan, uiTests: nil, uiTargets: ["ApplicationUITests"])

        // Then: the plan passes no argument.
        #expect(plan.defaultOptions.arguments.isEmpty)
        #expect(problems.count == 1)
    }

    @Test("a target of another kind, a target listed twice and an empty list are each reported")
    func targets() throws {
        // Given: a plan with a unit-test target and a repeated one, and a plan with none.
        let mixed = ["ApplicationUITests", "ApplicationUITests", "FeatureTests"].map { Fixtures.entry($0) }

        // When/Then: each fault is a line.
        #expect(try problems(entries: mixed) == [
            "the OnRequest plan lists a target twice: [\"ApplicationUITests\", \"ApplicationUITests\", \"FeatureTests\"]",
            "the OnRequest plan lists [\"FeatureTests\"], which no Projects/<Module>/UITests/ folder produces — it "
                + "holds UI-test targets only"
        ])
        #expect(try problems(entries: []) == ["the OnRequest plan lists no target"])
    }

    @Test("a configuration whose own arguments drop the plan's is reported")
    func configurationDropsTheArgument() throws {
        // Given: a ScreenCapture configuration with an argument of its own, which replaces the defaults.
        let configurations = [
            Fixtures.configuration("ScreenCapture", options: ["commandLineArgumentEntries": [["argument": "-x"]]]),
            Fixtures.configuration("NoScreenCapture", options: ["uiTestingScreenshotsLifetime": "keepNever"])
        ]

        // When/Then: the line names the configuration and what is lost.
        #expect(try problems(configurations: configurations) == [
            "the OnRequest plan's ScreenCapture configuration passes [\"-x\"], which replaces the plan's arguments and "
                + "drops [\"-runOnRequestTests YES\"]"
        ])
    }

    @Test("the whole check holds the plan to the shape, the tuning and the capture configurations of the others")
    func wholeCheck() {
        // Given: the passing repository whose OnRequest plan lacks its timeouts and its capture
        // configurations and selects a test by name.
        var plans = Fixtures.passingPlans
        plans["OnRequest"] = Fixtures.json(entries: [Fixtures.entry("ApplicationUITests", selectedTests: ["Slow"])],
                                           options: Fixtures.options(arguments: [Fixtures.onRequestArgument], timeouts: nil))

        // When: every rule runs.
        let problems = Fixtures.check(plans: plans).problems

        // Then: each rule reports the plan.
        #expect(problems == [
            "OnRequest.xctestplan selects tests by name in ApplicationUITests",
            "OnRequest.xctestplan does not enable test timeouts",
            "OnRequest.xctestplan has no ScreenCapture configuration — armador test selects it by platform on every "
                + "run of the plan",
            "OnRequest.xctestplan has no NoScreenCapture configuration — armador test selects it by platform on every "
                + "run of the plan"
        ])
    }

    @Test("a plan under a name armador does not know fails the check, with the names that exist")
    func unknownPlan() {
        // Given: the passing repository with one more plan, beside its Project.swift.
        // When: every rule runs.
        let problems = Fixtures.check(unknownPlans: ["Apps/Nightly.xctestplan"]).problems

        // Then: one line names the file, the plans there are, and where on-request UI tests go.
        #expect(problems == [
            "Apps/Nightly.xctestplan has a name armador does not know, so no rule reads it — the plans are Logic, "
                + "Snapshot, Accessibility, UITests, Contract, Showcase, OnRequest; UI tests run only on request go in "
                + "OnRequest"
        ])
    }

    @Test("the unknown plans are the ones a scheme places and the ones only the Tuist folder holds")
    func unknownPlansAreFound() {
        // Given: schemes that place a known and an unknown plan, and a folder with both, a third plan and
        // a file that is no plan.
        let located = ["Logic": "Apps/Logic.xctestplan", "Nightly": "Apps/Example/Nightly.xctestplan"]
        let files = ["Logic.xctestplan", "Nightly.xctestplan", "Slow.xctestplan", "OnRequest.xctestplan", "Workspace.swift"]

        // When: the unknown ones are listed.
        let unknown = TestPlanLocation.unknownPlans(located: located, folderFiles: files, tuistDirectory: "Apps")

        // Then: each once, the scheme's place winning over the folder's.
        #expect(unknown == ["Apps/Example/Nightly.xctestplan", "Apps/Slow.xctestplan"])
    }
}
