//
//  XcresultFixtures.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `xcresulttool` JSON taken from real bundles with the pinned Xcode (2026-09-27), for the TC-104 and
//  TC-89 readers. Trimmed — sibling tests, device lists and repeated repetitions removed as each
//  fixture says — and every absolute `sourceLocation` path dropped (no machine-local values); the node
//  types, names, identifiers and results kept are verbatim.
//

import Foundation

enum XcresultFixtures {
    /// xcsift 1.5.0's `flaky_tests` spelling of TC-87's cascade test, as it printed it for the 3D UI pass.
    static let cascadeXcsiftName = "FeatureSample3DUITests.FeatureSample3DUITests "
        + "testCascadeSelectionShowsDetail"
    /// …and of the 3D mode-bar test, as it printed it for the TC-89 fix run.
    static let modeBarXcsiftName = "FeatureSample3DUITests.FeatureSample3DUITests "
        + "testModeSwitchDrivesSelectionMode"

    /// `get test-results tests` on `build/TestResults-UITests-3D.xcresult` — the iOS UI lane's 3D pass,
    /// run with `-retry-tests-on-failure`. Two of its twelve tests: TC-87's cascade test, ONE attempt with
    /// an `XCTExpectFailure` block (result `Expected Failure`, no `Repetition` children), and the
    /// mode-bar test, passed first time. xcsift listed the cascade test in `flaky_tests` for this run.
    static let uiLaneExpectedFailure = """
    {"devices":[],"testNodes":[{"children":[{"children":[{"children":[
      {"children":[{"name":"iOS 27: XCUITest delivers only the first .menu Picker activation per run — TC-87",
                    "nodeType":"Expected Failure"}],
       "duration":"53s","durationInSeconds":53.45307898521423,
       "name":"testCascadeSelectionShowsDetail()",
       "nodeIdentifier":"FeatureSample3DUITests/testCascadeSelectionShowsDetail()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testCascadeSelectionShowsDetail",
       "nodeType":"Test Case","result":"Expected Failure"},
      {"duration":"20s","durationInSeconds":20.795430064201355,
       "name":"testModeSwitchDrivesSelectionMode()",
       "nodeIdentifier":"FeatureSample3DUITests/testModeSwitchDrivesSelectionMode()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testModeSwitchDrivesSelectionMode",
       "nodeType":"Test Case","result":"Passed"}
     ],"name":"FeatureSample3DUITests",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests",
       "nodeType":"Test Suite","result":"Passed"}],
     "name":"FeatureSample3DUITests",
     "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests",
     "nodeType":"UI test bundle","result":"Passed"}],
    "name":"UITests","nodeType":"Test Plan","result":"Passed"}]}
    """

    /// `get test-results tests` on `build/TestResults-TC89-fix.xcresult` — the two TC-89 tests run with
    /// `-test-iterations 10`. Three of each test's ten `Repetition` nodes are kept: the cascade test's
    /// are all `Expected Failure` (all ten were), and the mode-bar test keeps two passes and its one
    /// `Failed` repetition (the 8th of 10). xcsift listed BOTH tests in `flaky_tests` for this run.
    static let tc89Iterations = """
    {"devices":[],"testNodes":[{"children":[{"children":[{"children":[
      {"children":[
        {"children":[{"name":"iOS 27: XCUITest delivers only the first .menu Picker activation per run — TC-87",
                      "nodeType":"Expected Failure"}],
         "name":"Repetition 1","nodeIdentifier":"1","nodeType":"Repetition","result":"Expected Failure",
         "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testCascadeSelectionShowsDetail"},
        {"children":[{"name":"iOS 27: XCUITest delivers only the first .menu Picker activation per run — TC-87",
                      "nodeType":"Expected Failure"}],
         "name":"Repetition 2","nodeIdentifier":"2","nodeType":"Repetition","result":"Expected Failure",
         "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testCascadeSelectionShowsDetail"},
        {"children":[{"name":"iOS 27: XCUITest delivers only the first .menu Picker activation per run — TC-87",
                      "nodeType":"Expected Failure"}],
         "name":"Repetition 3","nodeIdentifier":"3","nodeType":"Repetition","result":"Expected Failure",
         "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testCascadeSelectionShowsDetail"}
       ],
       "name":"testCascadeSelectionShowsDetail()",
       "nodeIdentifier":"FeatureSample3DUITests/testCascadeSelectionShowsDetail()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testCascadeSelectionShowsDetail",
       "nodeType":"Test Case","result":"Expected Failure"},
      {"children":[
        {"name":"Repetition 7","nodeIdentifier":"7","nodeType":"Repetition","result":"Passed",
         "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testModeSwitchDrivesSelectionMode"},
        {"children":[{"name":"XCTAssertTrue failed - byFloor re-selects on switch-back","nodeType":"Failure Message"}],
         "name":"Repetition 8","nodeIdentifier":"8","nodeType":"Repetition","result":"Failed",
         "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testModeSwitchDrivesSelectionMode"},
        {"name":"Repetition 9","nodeIdentifier":"9","nodeType":"Repetition","result":"Passed",
         "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testModeSwitchDrivesSelectionMode"}
       ],
       "details":"9/10 (90%) passed, 1/10 (10%) failed",
       "name":"testModeSwitchDrivesSelectionMode()",
       "nodeIdentifier":"FeatureSample3DUITests/testModeSwitchDrivesSelectionMode()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testModeSwitchDrivesSelectionMode",
       "nodeType":"Test Case","result":"Failed"}
     ],"name":"FeatureSample3DUITests","nodeType":"Test Suite","result":"Failed"}],
     "name":"FeatureSample3DUITests","nodeType":"UI test bundle","result":"Failed"}],
    "name":"UITests","nodeType":"Test Plan","result":"Failed"}]}
    """

    /// `get test-results tests` on a scratch XCTest package run by the pinned `xcodebuild` with
    /// `-retry-tests-on-failure -test-iterations 3` — this repo has no bundle with a real retry. Three
    /// of its five tests: one that failed then passed (`First Run` / `Retry 1`), one that failed every
    /// attempt, and one with only an expected failure. Its unit-test bundle node is verbatim.
    static let retryRun = """
    {"devices":[],"testNodes":[{"children":[{"children":[{"children":[
      {"children":[
        {"name":"First Run","nodeIdentifier":"1","nodeType":"Repetition","result":"Failed",
         "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testAlwaysFails"},
        {"name":"Retry 1","nodeIdentifier":"2","nodeType":"Repetition","result":"Failed",
         "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testAlwaysFails"},
        {"name":"Retry 2","nodeIdentifier":"3","nodeType":"Repetition","result":"Failed",
         "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testAlwaysFails"}
       ],
       "details":"Failed after 3 retries","name":"testAlwaysFails()",
       "nodeIdentifier":"ProbeTests/testAlwaysFails()",
       "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testAlwaysFails",
       "nodeType":"Test Case","result":"Failed"},
      {"children":[{"name":"known defect — TC-87 shape","nodeType":"Expected Failure"}],
       "name":"testExpectedFailureOnly()","nodeIdentifier":"ProbeTests/testExpectedFailureOnly()",
       "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testExpectedFailureOnly",
       "nodeType":"Test Case","result":"Expected Failure"},
      {"children":[
        {"children":[{"name":"failed - first attempt fails on purpose","nodeType":"Failure Message"}],
         "name":"First Run","nodeIdentifier":"1","nodeType":"Repetition","result":"Failed",
         "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testFlakyThenPasses"},
        {"name":"Retry 1","nodeIdentifier":"2","nodeType":"Repetition","result":"Passed",
         "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testFlakyThenPasses"}
       ],
       "details":"⚠️ Passed after 1 retry","name":"testFlakyThenPasses()",
       "nodeIdentifier":"ProbeTests/testFlakyThenPasses()",
       "nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testFlakyThenPasses",
       "nodeType":"Test Case","result":"Passed"}
     ],"name":"ProbeTests","nodeType":"Test Suite","result":"Failed"}],
     "name":"RetryProbeTests","nodeIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests",
     "nodeType":"Unit test bundle","result":"Failed"}],
    "name":"RetryProbe","nodeType":"Test Plan","result":"Failed"}]}
    """

    /// `get test-results activities` for the scratch package's fail-once test, which recorded the TC-89
    /// title through `XCTContext.runActivity` on its first attempt and nothing on its retry — the
    /// re-press has never fired in a real lane, so this is its shape from the same API. Both
    /// `testRuns` are kept (device blocks dropped); a nested child was added to the failure activity's
    /// real (empty-titled) child to exercise the recursion.
    static let rePressActivities = """
    {"testIdentifier":"ProbeTests/testFlakyThenPasses()",
     "testIdentifierURL":"test://com.apple.xcode/RetryProbe/RetryProbeTests/ProbeTests/testFlakyThenPasses",
     "testName":"testFlakyThenPasses()",
     "testRuns":[
      {"activities":[
        {"activityType":"com.apple.dt.xctest.activity-type.userCreated","isAssociatedWithFailure":false,
         "startTime":1790493951.227,
         "title":"TC-89: held press 1 of 3 on segment 'mode_byLocation' did not commit — \
    the synthesized touch was not delivered as a hold"},
        {"childActivities":[{"isAssociatedWithFailure":false,"title":"",
                             "childActivities":[{"title":"TC-89: held press 2 of 3 on segment 'mode_byLocation' \
    did not commit — the synthesized touch was not delivered as a hold"}]}],
         "isAssociatedWithFailure":true,"startTime":1790493951.228,
         "title":"failed - first attempt fails on purpose"}
       ],
       "testPlanConfiguration":{"configurationId":"1","configurationName":"Test Scheme Action"}},
      {"activities":[],
       "testPlanConfiguration":{"configurationId":"1","configurationName":"Test Scheme Action"}}
     ]}
    """

    /// `get test-results activities` for the 3D mode-bar test in `build/TestResults-UITests-3D.xcresult`
    /// — a real UI test run with no re-press: three of its activities (XCTest's internal ones, one nested
    /// under another), device block dropped.
    static let ordinaryUIActivities = """
    {"testIdentifier":"FeatureSample3DUITests/testModeSwitchDrivesSelectionMode()",
     "testRuns":[{"activities":[
       {"activityType":"com.apple.dt.xctest.activity-type.internal","isAssociatedWithFailure":false,
        "startTime":1790467168.657,"title":"Start Test at 2026-09-27 01:59:28.657"},
       {"activityType":"com.apple.dt.xctest.activity-type.internal","isAssociatedWithFailure":false,
        "startTime":1790467168.678,"title":"Set Up"},
       {"activityType":"com.apple.dt.xctest.activity-type.internal",
        "childActivities":[{"activityType":"com.apple.dt.xctest.activity-type.internal","isAssociatedWithFailure":false,
                            "startTime":1790467168.68,"title":"Launch com.example.FeatureSample3DExample"}],
        "isAssociatedWithFailure":false,"startTime":1790467168.679,
        "title":"Open com.example.FeatureSample3DExample"}
     ]}]}
    """
}
