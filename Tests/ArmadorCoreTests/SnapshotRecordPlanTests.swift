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
    }
}
