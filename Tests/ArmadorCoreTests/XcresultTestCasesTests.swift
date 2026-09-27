//
//  XcresultTestCasesTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("XcresultTestCases")
struct XcresultTestCasesTests {
    /// The fixture's test cases; the parse must succeed.
    private func read(_ json: String) throws -> [XcresultTestCase] {
        try #require(XcresultTestCases(testsJSON: Data(json.utf8))).all
    }

    @Test("A UI lane's expected failure is one attempt, not flaky, and sits in a UI test bundle")
    func expectedFailureIsOneAttempt() throws {
        // Given: the 3D UI pass's tree, where TC-87's cascade test recorded only an expected failure.
        let json = XcresultFixtures.uiLaneExpectedFailure

        // When: the test cases are read.
        let cases = try read(json)

        // Then: both tests are found as UI tests, and neither has an attempt list or counts as flaky.
        #expect(cases.map(\.name) == [
            "testCascadeSelectionShowsDetail()",
            "testModeSwitchDrivesSelectionMode()"
        ])
        let cascade = try #require(cases.first)
        #expect(cascade.result == "Expected Failure")
        #expect(cascade.attemptResults.isEmpty, "one attempt carries no Repetition children")
        #expect(!cascade.isFlaky)
        #expect(cases.map(\.isUITest) == [true, true])
    }

    @Test("Iterations: all expected failures is not flaky; one failed repetition among passes is")
    func iterationsClassified() throws {
        // Given: the TC-89 bundle run with -test-iterations 10.
        let cases = try read(XcresultFixtures.tc89Iterations)

        // When: the two tests are looked up.
        let cascade = try #require(cases.first { $0.name == "testCascadeSelectionShowsDetail()" })
        let modeBar = try #require(cases.first { $0.name == "testModeSwitchDrivesSelectionMode()" })

        // Then: the cascade's repetitions never failed; the mode bar's mixed a failure with passes.
        #expect(cascade.attemptResults == ["Expected Failure", "Expected Failure", "Expected Failure"])
        #expect(!cascade.isFlaky)
        #expect(modeBar.attemptResults == ["Passed", "Failed", "Passed"])
        #expect(modeBar.isFlaky)
    }

    @Test("Retries: failed-then-passed is flaky, failed every attempt is not, a unit bundle is not UI")
    func retriesClassified() throws {
        // Given: a -retry-tests-on-failure run's tree (`First Run`, `Retry 1`, …).
        let cases = try read(XcresultFixtures.retryRun)

        // When: the flags are read per test.
        let flaky = Dictionary(uniqueKeysWithValues: cases.map { ($0.name, $0.isFlaky) })

        // Then: only the rescued test is flaky, and no test is taken for a UI test.
        #expect(flaky == ["testAlwaysFails()": false, "testExpectedFailureOnly()": false, "testFlakyThenPasses()": true])
        #expect(cases.map(\.isUITest) == [false, false, false])
    }

    @Test("The display name is xcsift's Target.Class method spelling, and the match keys cover the softer ones")
    func namesAndKeys() throws {
        // Given: the cascade test case from the UI lane.
        let cascade = try #require(try read(XcresultFixtures.uiLaneExpectedFailure).first)

        // When / Then: the name xcsift prints, and every key a flaky entry may use.
        #expect(cascade.displayName == XcresultFixtures.cascadeXcsiftName)
        #expect(cascade.matchKeys.isSuperset(of: [
            "FeatureSample3DUITests testCascadeSelectionShowsDetail",
            "testCascadeSelectionShowsDetail",
            "testCascadeSelectionShowsDetail()"
        ]))
    }

    @Test("Not a test tree reads as nil", arguments: [
        #"{"devices": []}"#,
        "Error: the bundle could not be opened",
        ""
    ])
    func unreadableIsNil(json: String) {
        // Given / When: a document of another shape, or no JSON.
        let cases = XcresultTestCases(testsJSON: Data(json.utf8))

        // Then: nothing is invented.
        #expect(cases == nil)
    }

    @Test("The xcrun arguments print the bundle's test tree as compact JSON")
    func xcrunArguments() {
        // Given / When / Then: `xcresulttool get test-results tests --compact` on the given bundle.
        let bundle = URL(fileURLWithPath: "/repo/build/TestResults-UITests.xcresult")
        #expect(XcresultTestCases.xcrunArguments(bundle: bundle) == [
            "xcresulttool", "get", "test-results", "tests", "--compact", "--path", "/repo/build/TestResults-UITests.xcresult"
        ])
    }
}
