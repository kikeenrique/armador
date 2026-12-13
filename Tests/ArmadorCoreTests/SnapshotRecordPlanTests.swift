//
//  SnapshotRecordPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("SnapshotRecordPlan")
struct SnapshotRecordPlanTests {
    @Test("derives the target, directories, and test filter from the module name")
    func derivations() {
        // Given/When: the plan for a module with no suite.
        let plan = SnapshotRecordPlan(module: "FeatureSearch")
        // Then: the target, both directories and the filter follow from the module name.
        #expect(plan.target == "FeatureSearchSnapshotTests")
        #expect(plan.testsDirectory == "Projects/FeatureSearch/SnapshotTests")
        #expect(plan.snapshotsDirectory == "Projects/FeatureSearch/SnapshotTests/__Snapshots__")
        #expect(plan.onlyTestingArgument == "-only-testing:FeatureSearchSnapshotTests")
        #expect(plan.suite == nil)
    }

    @Test("a suite narrows the test filter to one suite inside the target")
    func suiteNarrowing() {
        // Given/When: the plan for one suite of a module.
        let plan = SnapshotRecordPlan(module: "Application", suite: "MacPanelSnapshotTests")
        // Then: the filter names the suite inside the target.
        #expect(plan.onlyTestingArgument == "-only-testing:ApplicationSnapshotTests/MacPanelSnapshotTests")
        // The directories are the module's either way — narrowing changes what RUNS, not where the
        // references live, so the changed-refs report still watches the whole `__Snapshots__/`.
        #expect(plan.snapshotsDirectory == "Projects/Application/SnapshotTests/__Snapshots__")
    }

    @Test("a case-level filter passes through unchanged")
    func caseNarrowing() {
        // Given/When: the plan for one case of a suite.
        let plan = SnapshotRecordPlan(module: "Application", suite: "MacPanelSnapshotTests/places")
        // Then: the case path is appended verbatim.
        #expect(plan.onlyTestingArgument == "-only-testing:ApplicationSnapshotTests/MacPanelSnapshotTests/places")
    }

    @Test("an empty suite is treated as no filter, not as a trailing slash")
    func emptySuite() {
        // Given/When: the plan for an empty suite name.
        let plan = SnapshotRecordPlan(module: "DesignSystem", suite: "")
        // Then: the filter is the whole target.
        #expect(plan.onlyTestingArgument == "-only-testing:DesignSystemSnapshotTests")
    }
}
