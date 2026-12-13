//
//  XcresultResultFixtures.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `xcresulttool get test-results tests` JSON for the run summary's counts and Failed table, taken from
//  real bundles with the pinned Xcode. Each fixture but the green unit lane keeps every test case of its
//  bundle, so its counts can be compared with that bundle's `get test-results summary`; what is trimmed
//  is the device list (it carries a device id), the locale-formatted `duration` strings
//  (`durationInSeconds` is kept), `Runtime Warning` nodes, and the absolute root of each
//  `sourceLocation` path, replaced by `/repo` (no machine-local values). Node types, names,
//  identifiers, results, messages and lines are verbatim.
//

import Foundation

enum XcresultResultFixtures {
    /// A green unit lane: three passing Swift Testing tests of `build/TestResults-Unit-macOS.xcresult`,
    /// the suite as it appears there (the bundle held 1703 such passes and nothing else).
    static let greenUnitLane = """
    {"devices":[],"testNodes":[{"children":[{"children":[{"children":[
      {"durationInSeconds":0.20059776306152344,
       "name":"The peek detent hides everything below the pinned top row",
       "nodeIdentifier":"BottomPanelContentGateTests/peekDetentCollapsesContent()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationTests/BottomPanelContentGateTests/peekDetentCollapsesContent()",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":0.20056796073913574,
       "name":"A non-peek height detent is not mistaken for peek",
       "nodeIdentifier":"BottomPanelContentGateTests/otherHeightsAreExpanded()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationTests/BottomPanelContentGateTests/otherHeightsAreExpanded()",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":0.22129392623901367,
       "name":"The medium and large detents show the full content",
       "nodeIdentifier":"BottomPanelContentGateTests/raisedDetentsShowContent()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationTests/BottomPanelContentGateTests/raisedDetentsShowContent()",
       "nodeType":"Test Case","result":"Passed"}
     ],"name":"Bottom panel content gate (B4 P42)",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationTests/BottomPanelContentGateTests",
       "nodeType":"Test Suite","result":"Passed"}],
     "name":"ApplicationTests","nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationTests",
     "nodeType":"Unit test bundle","result":"Passed"}],
    "name":"Logic","nodeType":"Test Plan","result":"Passed"}]}
    """

    /// A red lane: a scratch package's ten tests (XCTest and Swift Testing) run by the pinned
    /// `xcodebuild test` — two passes, four failures (one with two failure messages, one parameterized
    /// with its failure under an `Arguments` child), two skips and two expected failures (`XCTExpectFailure`,
    /// `withKnownIssue`). Its `summary`: `passedTests` 2, `failedTests` 4, `skippedTests` 2,
    /// `expectedFailures` 2, `totalTestCount` 10. A raw string: the Swift Testing messages carry `\n`.
    static let redProbeLane = #"""
    {"devices":[],"testNodes":[{"children":[{"children":[{"children":[
      {"children":[{"name":"XCTAssertEqual failed: (\"1\") is not equal to (\"2\") - one is not two",
                    "nodeType":"Failure Message",
                    "sourceLocation":{"filePath":"/repo/FailProbe/Tests/FailProbeTests/XCTestProbe.swift","lineNumber":9}}],
       "durationInSeconds":0.57972002029418945,"name":"testAssertEqualFails()",
       "nodeIdentifier":"XCTestProbe/testAssertEqualFails()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/XCTestProbe/testAssertEqualFails",
       "nodeType":"Test Case","result":"Failed"},
      {"children":[{"name":"known defect — TC-87 shape","nodeType":"Expected Failure"}],
       "durationInSeconds":0.0015959739685058594,"name":"testExpectedFailureOnly()",
       "nodeIdentifier":"XCTestProbe/testExpectedFailureOnly()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/XCTestProbe/testExpectedFailureOnly",
       "nodeType":"Test Case","result":"Expected Failure"},
      {"durationInSeconds":0.0008890628814697266,"name":"testPlainPass()",
       "nodeIdentifier":"XCTestProbe/testPlainPass()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/XCTestProbe/testPlainPass",
       "nodeType":"Test Case","result":"Passed"},
      {"children":[{"name":"Test skipped - not on this host","nodeType":"Skip Message"}],
       "durationInSeconds":0.001782059669494629,"name":"testSkipped()",
       "nodeIdentifier":"XCTestProbe/testSkipped()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/XCTestProbe/testSkipped",
       "nodeType":"Test Case","result":"Skipped"},
      {"children":[{"name":"failed - first failure","nodeType":"Failure Message",
                    "sourceLocation":{"filePath":"/repo/FailProbe/Tests/FailProbeTests/XCTestProbe.swift","lineNumber":13}},
                   {"name":"failed - second failure","nodeType":"Failure Message",
                    "sourceLocation":{"filePath":"/repo/FailProbe/Tests/FailProbeTests/XCTestProbe.swift","lineNumber":14}}],
       "durationInSeconds":0.001701951026916504,"name":"testTwoFailures()",
       "nodeIdentifier":"XCTestProbe/testTwoFailures()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/XCTestProbe/testTwoFailures",
       "nodeType":"Test Case","result":"Failed"}
     ],"name":"XCTestProbe","nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/XCTestProbe",
       "nodeType":"Test Suite","result":"Failed"},
     {"children":[
      {"children":[{"name":"Test skipped: switched off","nodeType":"Skip Message"}],
       "name":"disabled","nodeIdentifier":"SwiftTestingProbe/disabled()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/SwiftTestingProbe/disabled()",
       "nodeType":"Test Case","result":"Skipped"},
      {"children":[{"name":"tracked elsewhere","nodeType":"Expected Failure"}],
       "durationInSeconds":0.0006308555603027344,"name":"known issue",
       "nodeIdentifier":"SwiftTestingProbe/knownIssue()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/SwiftTestingProbe/knownIssue()",
       "nodeType":"Test Case","result":"Expected Failure"},
      {"durationInSeconds":5.4121017456054688e-05,"name":"passes","nodeIdentifier":"SwiftTestingProbe/passes()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/SwiftTestingProbe/passes()",
       "nodeType":"Test Case","result":"Passed"},
      {"children":[{"name":"Expectation failed: value == 4\nvalue → 3: three is not four","nodeType":"Failure Message",
                    "sourceLocation":{"filePath":"/repo/FailProbe/Tests/FailProbeTests/SwiftTestingProbe.swift",
                                      "lineNumber":13}}],
       "durationInSeconds":0.00027489662170410156,"name":"expect fails",
       "nodeIdentifier":"SwiftTestingProbe/expectFails()",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/SwiftTestingProbe/expectFails()",
       "nodeType":"Test Case","result":"Failed"},
      {"children":[
        {"durationInSeconds":5.817413330078125e-05,"name":"1","nodeType":"Arguments","result":"Passed"},
        {"children":[{"name":"Expectation failed: value == 1\nvalue → 2","nodeType":"Failure Message",
                      "sourceLocation":{"filePath":"/repo/FailProbe/Tests/FailProbeTests/SwiftTestingProbe.swift",
                                        "lineNumber":28}}],
         "durationInSeconds":0.0005359649658203125,"name":"2","nodeType":"Arguments","result":"Failed"}],
       "durationInSeconds":0.0002970695495605469,"name":"parameterized",
       "nodeIdentifier":"SwiftTestingProbe/parameterized(value:)",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/SwiftTestingProbe/parameterized(value:)",
       "nodeType":"Test Case","result":"Failed"}
     ],"name":"Swift Testing probe",
       "nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests/SwiftTestingProbe",
       "nodeType":"Test Suite","result":"Failed"}],
     "name":"FailProbeTests","nodeIdentifierURL":"test://com.apple.xcode/FailProbe/FailProbeTests",
     "nodeType":"Unit test bundle","result":"Failed"}],
    "name":"FailProbe","nodeType":"Test Plan","result":"Failed"}]}
    """#

    /// The WHOLE `build/TestResults-UITests-3D.xcresult` tree — the iOS UI lane's 3D pass, green, all
    /// twelve tests: eleven passes and the cascade test as an `Expected Failure` (xcsift listed that
    /// test under `failed_tests` and counted `2 failed` for this run). Its `summary`:
    /// `passedTests` 11, `failedTests` 0, `skippedTests` 0, `expectedFailures` 1, `totalTestCount` 12.
    static let uiLane3D = """
    {"devices":[],"testNodes":[{"children":[
     {"children":[{"children":[
      {"durationInSeconds":23.056357979774475,"name":"test3DTabShowsPreviewAndPassesAudit()",
       "nodeIdentifier":"DetailWindowUITests/test3DTabShowsPreviewAndPassesAudit()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationUITests/DetailWindowUITests/test3DTabShowsPreviewAndPassesAudit",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":8.3526040315628052,"name":"testDeepLinkOpensDetail()",
       "nodeIdentifier":"DetailWindowUITests/testDeepLinkOpensDetail()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationUITests/DetailWindowUITests/testDeepLinkOpensDetail",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":7.822471022605896,"name":"testExpanding3DSuspendsDetailAndOpensVolume()",
       "nodeIdentifier":"DetailWindowUITests/testExpanding3DSuspendsDetailAndOpensVolume()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationUITests/DetailWindowUITests/testExpanding3DSuspendsDetailAndOpensVolume",
       "nodeType":"Test Case","result":"Passed"}
      ],"name":"DetailWindowUITests",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationUITests/DetailWindowUITests",
       "nodeType":"Test Suite","result":"Passed"}],
      "name":"ApplicationUITests","nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/ApplicationUITests",
      "nodeType":"UI test bundle","result":"Passed"},
     {"children":[{"children":[
      {"durationInSeconds":10.210828065872192,"name":"testToggleFlipsSelection()",
       "nodeIdentifier":"FeatureSample3DUITests/testToggleFlipsSelection()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testToggleFlipsSelection",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":8.2104560136795044,"name":"testEmptyShowsEmptyState()",
       "nodeIdentifier":"FeatureSample3DUITests/testEmptyShowsEmptyState()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testEmptyShowsEmptyState",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":6.2504719495773315,"name":"testPresetLaunchesToDetail()",
       "nodeIdentifier":"FeatureSample3DUITests/testPresetLaunchesToDetail()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testPresetLaunchesToDetail",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":10.852795958518982,"name":"testFailedLoadShowsErrorAndRetry()",
       "nodeIdentifier":"FeatureSample3DUITests/testFailedLoadShowsErrorAndRetry()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testFailedLoadShowsErrorAndRetry",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":18.114929914474487,"name":"testInteractionStaysOnMainThread()",
       "nodeIdentifier":"FeatureSample3DUITests/testInteractionStaysOnMainThread()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testInteractionStaysOnMainThread",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":9.7833539247512817,"name":"testFullscreenPassesAccessibilityAudit()",
       "nodeIdentifier":"FeatureSample3DUITests/testFullscreenPassesAccessibilityAudit()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testFullscreenPassesAccessibilityAudit",
       "nodeType":"Test Case","result":"Passed"},
      {"children":[{"name":"iOS 27: XCUITest delivers only the first .menu Picker activation per run — TC-87",
                    "nodeType":"Expected Failure"}],
       "durationInSeconds":35.377089977264404,"name":"testCascadeSelectionShowsDetail()",
       "nodeIdentifier":"FeatureSample3DUITests/testCascadeSelectionShowsDetail()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testCascadeSelectionShowsDetail",
       "nodeType":"Test Case","result":"Expected Failure"},
      {"durationInSeconds":16.376253962516785,"name":"testModeSwitchDrivesSelectionMode()",
       "nodeIdentifier":"FeatureSample3DUITests/testModeSwitchDrivesSelectionMode()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testModeSwitchDrivesSelectionMode",
       "nodeType":"Test Case","result":"Passed"},
      {"durationInSeconds":8.5364129543304443,"name":"testSelectingRowDrivesSelection()",
       "nodeIdentifier":"FeatureSample3DUITests/testSelectingRowDrivesSelection()",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests/testSelectingRowDrivesSelection",
       "nodeType":"Test Case","result":"Passed"}
      ],"name":"FeatureSample3DUITests",
       "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests/FeatureSample3DUITests",
       "nodeType":"Test Suite","result":"Passed"}],
      "name":"FeatureSample3DUITests",
      "nodeIdentifierURL":"test://com.apple.xcode/ExampleApp/FeatureSample3DUITests",
      "nodeType":"UI test bundle","result":"Passed"}
    ],"name":"UITests","nodeType":"Test Plan","result":"Passed"}]}
    """
}
