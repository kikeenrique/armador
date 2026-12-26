//
//  TestPlanCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// `armador check-test-plans` over a whole repository as read: which files are optional, and how an
/// unreadable plan or an empty `Projects/` is reported.
@Suite("TestPlanCheck — the whole repository")
struct TestPlanCheckTests {
    @Test("a repository whose plans, parts file and manifests keep every rule has no problem")
    func passingRepositoryHasNoProblem() {
        // Given: the passing fixture repository.
        let check = TestPlanFixtures.check()

        // When: every rule runs.
        let problems = check.problems

        // Then: nothing is reported.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("the Contract, Showcase and OnRequest plans, the parts file and the manifests are optional")
    func optionalFilesMayBeAbsent() {
        // Given: only the four structural plans, no parts file and no manifest.
        var plans = TestPlanFixtures.passingPlans
        plans["Contract"] = nil
        plans["Showcase"] = nil
        plans["OnRequest"] = nil
        let check = TestPlanFixtures.check(plans: plans, partsFile: nil, manifests: [:])

        // When: every rule runs.
        let problems = check.problems

        // Then: their absence is no problem.
        #expect(problems.isEmpty, "\(problems)")
    }

    @Test("a structural plan nothing needs may be absent; one the folder convention needs may not")
    func absentStructuralPlan() {
        // Given: a repository without Accessibility.xctestplan, once with no AccessibilityTests folder
        // and once with one.
        var plans = TestPlanFixtures.passingPlans
        plans["Accessibility"] = nil
        var modules = TestPlanFixtures.modules
        modules["Application"]?.remove("AccessibilityTests")

        // When: every rule runs on each.
        let unneeded = TestPlanFixtures.check(plans: plans, modules: modules).problems
        let needed = TestPlanFixtures.check(plans: plans).problems

        // Then: only the second is reported, naming the target that would run nowhere.
        #expect(unneeded.isEmpty, "\(unneeded)")
        #expect(needed == [
            "Accessibility.xctestplan does not exist, yet the folder convention implies [\"ApplicationAccessibilityTests\"]"
        ])
    }

    @Test("a plan that is not a test plan is reported by file name")
    func unreadablePlan() {
        // Given: a Snapshot plan that is not JSON.
        var plans = TestPlanFixtures.passingPlans
        plans["Snapshot"] = "not json"

        // When: every rule runs.
        let problems = TestPlanFixtures.check(plans: plans).problems

        // Then: the file is named as unreadable, and the targets it should list as missing.
        #expect(problems.contains("Snapshot.xctestplan: not a test plan with a `testTargets` list"))
        #expect(problems.contains { $0.hasPrefix("Snapshot.xctestplan does not exist") })
    }

    @Test("a Projects/ folder with no module is reported, since nothing could be checked")
    func noModule() {
        // Given: no module directory.
        // When: every rule runs.
        let problems = TestPlanFixtures.check(modules: ["tools": ["Tests"]]).problems

        // Then: the empty derivation is named first.
        #expect(problems.first?.hasPrefix("Projects/ holds no module") == true, "\(problems)")
    }
}
