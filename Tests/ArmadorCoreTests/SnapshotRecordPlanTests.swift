//
//  SnapshotRecordPlanTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("SnapshotRecordPlan")
struct SnapshotRecordPlanTests {
    @Test("derives the target, directories, and test filter from the module name")
    func derivations() {
        let plan = SnapshotRecordPlan(module: "FeatureSearch")
        #expect(plan.target == "FeatureSearchSnapshotTests")
        #expect(plan.testsDirectory == "Projects/FeatureSearch/SnapshotTests")
        #expect(plan.snapshotsDirectory == "Projects/FeatureSearch/SnapshotTests/__Snapshots__")
        #expect(plan.onlyTestingArgument == "-only-testing:FeatureSearchSnapshotTests")
        #expect(plan.suite == nil)
    }

    @Test("a suite narrows the test filter to one suite inside the target")
    func suiteNarrowing() {
        let plan = SnapshotRecordPlan(module: "Application", suite: "MacPanelSnapshotTests")
        #expect(plan.onlyTestingArgument == "-only-testing:ApplicationSnapshotTests/MacPanelSnapshotTests")
        // The directories are the module's either way — narrowing changes what RUNS, not where the
        // references live, so the changed-refs report still watches the whole `__Snapshots__/`.
        #expect(plan.snapshotsDirectory == "Projects/Application/SnapshotTests/__Snapshots__")
    }

    @Test("a case-level filter passes through unchanged")
    func caseNarrowing() {
        let plan = SnapshotRecordPlan(module: "Application", suite: "MacPanelSnapshotTests/places")
        #expect(plan.onlyTestingArgument == "-only-testing:ApplicationSnapshotTests/MacPanelSnapshotTests/places")
    }

    @Test("an empty suite is treated as no filter, not as a trailing slash")
    func emptySuite() {
        let plan = SnapshotRecordPlan(module: "DesignSystem", suite: "")
        #expect(plan.onlyTestingArgument == "-only-testing:DesignSystemSnapshotTests")
    }
}
