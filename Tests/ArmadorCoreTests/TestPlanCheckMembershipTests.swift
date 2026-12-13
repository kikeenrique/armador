//
//  TestPlanCheckMembershipTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// The membership rule of `armador check-test-plans`: every target the folder convention implies is in
/// exactly one structural plan.
@Suite("TestPlanCheck — structural plan membership")
struct TestPlanCheckMembershipTests {
    private typealias Fixtures = TestPlanFixtures

    /// The four structural plans of the passing repository, with `replacing` swapped in.
    private func plans(replacing name: String, with entries: [[String: Any]]) throws -> [String: TestPlanFile] {
        var plans: [String: TestPlanFile] = [:]
        for lane in TestPlanCheck.structuralPlanNames {
            plans[lane] = try TestPlanFile(name: lane, json: Fixtures.passingPlans[lane] ?? "")
        }
        plans[name] = try Fixtures.plan(name, entries: entries)
        return plans
    }

    private var expected: [String: Set<String>] {
        TestPlanCheck.expectedTargets(modules: Fixtures.modules)
    }

    @Test("the convention maps each test folder of a module with Sources/ to its lane's target name")
    func expectedTargetsFollowTheFolders() {
        // Given: two modules and a folder without Sources/.
        // When: the expected targets are derived.
        let expected = expected

        // Then: each test folder names one target in its lane, and the folder without Sources/ none.
        #expect(expected == [
            "Logic": ["FeatureTests", "ApplicationTests"],
            "Snapshot": ["FeatureSnapshotTests"],
            "Accessibility": ["ApplicationAccessibilityTests"],
            "UITests": ["ApplicationUITests"]
        ])
    }

    @Test("plans that list exactly the implied targets pass")
    func passing() throws {
        // Given: the passing structural plans.
        let plans = try plans(replacing: "Snapshot", with: [Fixtures.entry("FeatureSnapshotTests")])

        // When/Then: nothing is reported.
        #expect(TestPlanCheck.membershipProblems(plans: plans, expected: expected).isEmpty)
    }

    @Test("a target the convention implies but no plan lists is missing")
    func missingTarget() throws {
        // Given: a Logic plan without ApplicationTests.
        let plans = try plans(replacing: "Logic", with: [Fixtures.entry("FeatureTests", parallel: true)])

        // When: membership is checked.
        let problems = TestPlanCheck.membershipProblems(plans: plans, expected: expected)

        // Then: the target is named as running in no lane.
        #expect(problems == ["Logic.xctestplan is missing [\"ApplicationTests\"] — those targets run in NO lane"])
    }

    @Test("a listed target no folder produces is surplus")
    func surplusTarget() throws {
        // Given: a Snapshot plan that also lists a target nothing produces.
        let plans = try plans(replacing: "Snapshot",
                              with: [Fixtures.entry("FeatureSnapshotTests"), Fixtures.entry("GoneSnapshotTests")])

        // When: membership is checked.
        let problems = TestPlanCheck.membershipProblems(plans: plans, expected: expected)

        // Then: the surplus target is named.
        #expect(problems == [
            "Snapshot.xctestplan lists [\"GoneSnapshotTests\"], which no Projects/<Module>/ folder produces"
        ])
    }

    @Test("a target listed twice in one plan is reported")
    func listedTwice() throws {
        // Given: a UITests plan listing its target twice.
        let plans = try plans(replacing: "UITests",
                              with: [Fixtures.entry("ApplicationUITests"), Fixtures.entry("ApplicationUITests")])

        // When: membership is checked.
        let problems = TestPlanCheck.membershipProblems(plans: plans, expected: expected)

        // Then: the duplicate is named.
        #expect(problems == [
            "UITests.xctestplan lists a target twice: [\"ApplicationUITests\", \"ApplicationUITests\"]"
        ])
    }

    @Test("a target in two structural plans is reported, besides being surplus in the second")
    func inTwoLanes() throws {
        // Given: a Snapshot plan that also lists FeatureTests, which Logic lists.
        let plans = try plans(replacing: "Snapshot",
                              with: [Fixtures.entry("FeatureSnapshotTests"), Fixtures.entry("FeatureTests")])

        // When: membership is checked.
        let problems = TestPlanCheck.membershipProblems(plans: plans, expected: expected)

        // Then: both lanes are named.
        #expect(problems.contains("FeatureTests is in both Logic and Snapshot — a target belongs to one lane"))
    }
}
