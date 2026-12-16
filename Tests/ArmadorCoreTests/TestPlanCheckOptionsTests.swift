//
//  TestPlanCheckOptionsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The per-plan rules of `armador check-test-plans`: no identifier lists, coverage and containers, and
/// the lane's tuning.
@Suite("TestPlanCheck — identifier lists, coverage, containers, tuning")
struct TestPlanCheckOptionsTests {
    private typealias Fixtures = TestPlanFixtures

    // MARK: - Identifier lists

    @Test("a plan that selects or skips tests by name is reported, once per list")
    func identifierLists() throws {
        // Given: a plan with one clean entry and one carrying both lists.
        let plan = try Fixtures.plan("Logic", entries: [
            Fixtures.entry("FeatureTests"),
            Fixtures.entry("ApplicationTests", selectedTests: ["Suite/test()"], skippedTests: ["Suite/other()"])
        ])

        // When: the identifier-list rule runs.
        let problems = TestPlanCheck.identifierListProblems(plan)

        // Then: both lists of the second entry are named, and the first passes.
        #expect(problems == [
            "Logic.xctestplan selects tests by name in ApplicationTests",
            "Logic.xctestplan skips tests by name in ApplicationTests"
        ])
    }

    // MARK: - Coverage, version, containers

    @Test("a plan with coverage, version 1 and the project's container passes")
    func optionsPass() throws {
        // Given: a passing plan.
        let plan = try Fixtures.plan("Snapshot", entries: [Fixtures.entry("FeatureSnapshotTests")])

        // When/Then: the rule reports nothing for the app's project name.
        #expect(TestPlanCheck.optionsAndContainerProblems(plan, projectName: Fixtures.projectName).isEmpty)
    }

    @Test("coverage off, another version, another container and an empty identifier are each reported")
    func optionsFail() throws {
        // Given: a plan breaking all four.
        let plan = try Fixtures.plan("Snapshot",
                                     entries: [Fixtures.entry("FeatureSnapshotTests",
                                                              container: "container:Other.xcodeproj",
                                                              identifier: "")],
                                     options: Fixtures.options(coverage: nil),
                                     version: 2)

        // When: the rule runs for the app's project name.
        let problems = TestPlanCheck.optionsAndContainerProblems(plan, projectName: Fixtures.projectName)

        // Then: each is named, the container against the spelling the project name derives.
        #expect(problems == [
            "Snapshot.xctestplan does not enable codeCoverage",
            "Snapshot.xctestplan is version 2, not 1",
            "Snapshot.xctestplan spells FeatureSnapshotTests's container as 'container:Other.xcodeproj', not "
                + "'container:ExampleApp.xcodeproj' — Tuist drops a plan whose container it cannot resolve, and the "
                + "lane then runs nothing",
            "Snapshot.xctestplan gives FeatureSnapshotTests an empty identifier"
        ])
    }

    // MARK: - Tuning

    @Test("a plan at armador's allowances, with diagnostics off, no repetition and explicit parallelism passes")
    func tuningPasses() throws {
        // Given: a parallel Logic plan and a serial UITests plan.
        let logic = try Fixtures.plan("Logic", entries: [Fixtures.entry("FeatureTests", parallel: true)])
        let ui = try Fixtures.plan("UITests", entries: [Fixtures.entry("ApplicationUITests", parallel: false)])

        // When/Then: neither is reported.
        #expect(TestPlanCheck.tuningProblems(logic, parallel: true).isEmpty)
        #expect(TestPlanCheck.tuningProblems(ui, parallel: false).isEmpty)
    }

    @Test("timeouts off, other allowances, other diagnostics and repetition are each reported")
    func tuningOptionsFail() throws {
        // Given: a plan whose defaults break every tuning option, and a configuration that repeats.
        let plan = try Fixtures.plan("UITests",
                                     entries: [Fixtures.entry("ApplicationUITests")],
                                     options: Fixtures.options(timeouts: false,
                                                               defaultAllowance: 60,
                                                               maximumAllowance: nil,
                                                               diagnostics: "never",
                                                               repetition: "retryOnFailure",
                                                               interop: nil),
                                     configurations: [Fixtures.configuration("Retry", options: [
                                         "testRepetitionMode": "untilFailure",
                                         "testInteropMode": "limited"
                                     ])])

        // When: the tuning rule runs.
        let problems = TestPlanCheck.tuningProblems(plan, parallel: false)

        // Then: each option is named, the configuration by its name.
        #expect(problems == [
            "UITests.xctestplan does not enable test timeouts",
            "UITests.xctestplan's default allowance is not 120.0 s",
            "UITests.xctestplan's maximum allowance is not 300.0 s",
            "UITests.xctestplan does not set diagnosticCollectionPolicy to Never",
            "UITests.xctestplan repeats tests (retryOnFailure)",
            "UITests.xctestplan's Retry repeats tests",
            "UITests.xctestplan does not set testInteropMode to complete — an assertion of the other test "
                + "framework would only warn, and its test pass",
            "UITests.xctestplan's Retry sets testInteropMode to limited, not complete"
        ])
    }

    @Test("a target whose parallelism is absent or differs from the lane's is reported")
    func parallelismFails() throws {
        // Given: a Logic plan with one target unstated and one serial.
        let plan = try Fixtures.plan("Logic", entries: [
            Fixtures.entry("FeatureTests", parallel: nil),
            Fixtures.entry("ApplicationTests", parallel: false)
        ])

        // When: the tuning rule runs for the parallel lane.
        let problems = TestPlanCheck.tuningProblems(plan, parallel: true)

        // Then: both targets are named with what they say.
        #expect(problems == [
            "Logic.xctestplan gives FeatureTests parallelizable absent, not true",
            "Logic.xctestplan gives ApplicationTests parallelizable false, not true"
        ])
    }
}
