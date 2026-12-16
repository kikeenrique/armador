//
//  TestRunUITestFindingsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// What `armador test` prints about a run the result bundle and the raw log can say more of than the
/// counts: an `-only-testing` selector that matched nothing, a warning a passed test recorded, a
/// relaunched test runner, the device line, and a `UITests` plan without the configuration a run selects.
@Suite("armador test — what a UI run with Swift Testing showed")
struct TestRunUITestFindingsTests {
    /// An XCTest method (no parentheses in its URL) and a Swift Testing function (with them), in one bundle.
    private let mixed = XcresultTestCases([
        XcresultTestCase(identifierURL: "test://com.apple.xcode/Example/ExampleUITests/LegacyUITests/testLaunch",
                         identifier: "LegacyUITests/testLaunch()",
                         name: "testLaunch()",
                         result: XcresultTestCase.passedResult),
        XcresultTestCase(identifierURL: "test://com.apple.xcode/Example/ExampleUITests/LaunchTests/opensTheList()",
                         identifier: "LaunchTests/opensTheList()",
                         name: "opensTheList()",
                         result: XcresultTestCase.passedResult),
        XcresultTestCase(identifierURL: "test://com.apple.xcode/Example/ExampleTests/Parsing/reads(input:)?args=31",
                         identifier: "Parsing/reads(input:)",
                         name: "reads(input:)",
                         result: XcresultTestCase.passedResult)
    ])

    // MARK: - -only-testing selectors

    @Test("each selector that leads an executed test's path matches; XCTest without (), Swift Testing with")
    func matchedSelectorsAreSilent() {
        // Given: a target, a suite, an XCTest method, a Swift Testing function and a parameterized one.
        let coverage = OnlyTestingCoverage(selectors: [
            "ExampleUITests",
            "ExampleUITests/LaunchTests",
            "ExampleUITests/LegacyUITests/testLaunch",
            "ExampleUITests/LaunchTests/opensTheList()",
            "ExampleTests/Parsing/reads(input:)"
        ], bundle: mixed)

        // When/Then: every selector matched, so nothing is printed.
        #expect(coverage.unmatched.isEmpty)
        #expect(coverage.lines.isEmpty)
    }

    @Test("a Swift Testing function named without () beside a live selector is named, with the spelling that runs it")
    func swiftTestingWithoutParentheses() {
        // Given: the function named without its parentheses, and its twin with them, which ran.
        let coverage = OnlyTestingCoverage(selectors: [
            "ExampleUITests/LaunchTests/opensTheList",
            "ExampleUITests/LaunchTests/opensTheList()"
        ], bundle: mixed)

        // When/Then: the dead selector alone is reported, saying Swift Testing wants the parentheses.
        #expect(coverage.lines == [
            "⚠︎ -only-testing:ExampleUITests/LaunchTests/opensTheList matched no test that ran — Swift Testing "
                + "names a function with its parentheses: -only-testing:ExampleUITests/LaunchTests/opensTheList()"
        ])
    }

    @Test("a selector matching nothing is named; one that names a test with no parentheses suggests them")
    func unmatchedSelectors() {
        // Given: a target that did not run, and a test-shaped selector with no executed twin.
        let coverage = OnlyTestingCoverage(selectors: ["OtherTests", "ExampleUITests/LaunchTests/closes"],
                                           bundle: mixed)

        // When/Then: one line each, the test-shaped one with the hint.
        #expect(coverage.lines == [
            "⚠︎ -only-testing:OtherTests matched no test that ran",
            "⚠︎ -only-testing:ExampleUITests/LaunchTests/closes matched no test that ran — if it names a Swift "
                + "Testing function, add its parentheses: -only-testing:ExampleUITests/LaunchTests/closes()"
        ])
    }

    @Test("selectors are read in both spellings, and a component prefix is not a match")
    func selectorsAndPrefixes() {
        // Given: the one-token and two-token spellings among other arguments.
        let arguments = ["-testPlan", "UITests", "-only-testing:ExampleUITests/Launch", "-only-testing", "Other/X"]

        // When: they are read and matched.
        let selectors = OnlyTestingCoverage.selectors(in: arguments)
        let coverage = OnlyTestingCoverage(selectors: selectors, bundle: mixed)

        // Then: both are found, and `Launch` does not match the suite `LaunchTests`.
        #expect(selectors == ["ExampleUITests/Launch", "Other/X"])
        #expect(coverage.unmatched == ["ExampleUITests/Launch", "Other/X"])
    }

    // MARK: - Warnings on passed tests

    @Test("a Runtime Warning node and a failure message on a passed test are read as its warnings")
    func warningsAreParsed() throws {
        // Given: a passed test with a runtime warning, and one whose issue the bundle keeps as a message.
        let json = #"""
        {"testNodes":[{"nodeType":"Test Plan","name":"UITests","children":[
          {"nodeType":"Test Case","name":"opensTheList()","nodeIdentifier":"LaunchTests/opensTheList()",
           "nodeIdentifierURL":"test://com.apple.xcode/Example/ExampleUITests/LaunchTests/opensTheList()",
           "result":"Passed","children":[{"nodeType":"Runtime Warning","name":"XCTFail: no list",
           "sourceLocation":{"filePath":"/repo/UITests/LaunchTests.swift","lineNumber":12}}]},
          {"nodeType":"Test Case","name":"closes()","nodeIdentifier":"LaunchTests/closes()",
           "nodeIdentifierURL":"test://com.apple.xcode/Example/ExampleUITests/LaunchTests/closes()",
           "result":"Passed","children":[{"nodeType":"Failure Message","name":"XCTAssertTrue failed"}]}
        ]}]}
        """#
        let cases = try #require(XcresultTestCases(testsJSON: Data(json.utf8)))

        // When/Then: both tests carry their warning.
        #expect(cases.all[0].warningsOnPass == [
            XcresultFailureMessage(message: "XCTFail: no list", file: "/repo/UITests/LaunchTests.swift", line: 12)
        ])
        #expect(cases.all[1].warningsOnPass == [XcresultFailureMessage(message: "XCTAssertTrue failed")])
    }

    @Test("a Runtime Warning node grouping several warnings is read as its children, each with its place")
    func groupedWarningsAreParsed() throws {
        // Given: a passed test whose two warnings the bundle groups under one "Multiple Runtime Warnings"
        // node, the children shaped like a failure message (a text and an optional `sourceLocation`), and
        // a passed test with one warning and no child.
        let json = #"""
        {"testNodes":[{"nodeType":"Test Plan","name":"Logic","children":[
          {"nodeType":"Test Case","name":"assertsInside()","nodeIdentifier":"ProbeTests/assertsInside()",
           "nodeIdentifierURL":"test://com.apple.xcode/Example/ExampleTests/ProbeTests/assertsInside()",
           "result":"Passed","children":[{"nodeType":"Runtime Warning","name":"Multiple Runtime Warnings",
           "sourceLocation":{"filePath":"/repo/Tests/ProbeTests.swift","lineNumber":20},"children":[
             {"nodeType":"Runtime Warning","name":"failed - first text",
              "sourceLocation":{"filePath":"/repo/Tests/ProbeTests.swift","lineNumber":21}},
             {"nodeType":"Runtime Warning","name":"second text"}]}]},
          {"nodeType":"Test Case","name":"warnsOnce()","nodeIdentifier":"ProbeTests/warnsOnce()",
           "nodeIdentifierURL":"test://com.apple.xcode/Example/ExampleTests/ProbeTests/warnsOnce()",
           "result":"Passed","children":[{"nodeType":"Runtime Warning","name":"single text",
           "sourceLocation":{"filePath":"/repo/Tests/ProbeTests.swift","lineNumber":30}}]}
        ]}]}
        """#
        let cases = try #require(XcresultTestCases(testsJSON: Data(json.utf8)))

        // When: the console lines are built from the bundle.
        let results = TestRunResults(bundle: cases, report: nil, repositoryRoot: "/repo")
        let lines = TestRunConsoleLines(results: results).passedTestWarningLines

        // Then: the grouping node's text is gone, each child keeps its own place (none when it has
        // none), the single warning reads as before, and the count is of the three real warnings.
        #expect(cases.all[0].warningsOnPass == [
            XcresultFailureMessage(message: "failed - first text", file: "/repo/Tests/ProbeTests.swift", line: 21),
            XcresultFailureMessage(message: "second text")
        ])
        #expect(lines == [
            "⚠︎ 2 passed tests recorded 3 warnings (a warning does not fail a test):",
            "  ⚠︎ ExampleTests.ProbeTests assertsInside() — failed - first text — Tests/ProbeTests.swift:21",
            "  ⚠︎ ExampleTests.ProbeTests assertsInside() — second text",
            "  ⚠︎ ExampleTests.ProbeTests warnsOnce() — single text — Tests/ProbeTests.swift:30"
        ])
    }

    @Test("a retried test's failed attempt and a failed test are not warnings on a pass")
    func failuresAreNotWarnings() {
        // Given: a test a retry rescued, and a failed one, each with a failure message.
        let message = XcresultFailureMessage(message: "failed")
        let rescued = XcresultTestCase(identifierURL: "",
                                       identifier: "",
                                       name: "a()",
                                       result: "Passed",
                                       attemptResults: ["Failed", "Passed"],
                                       failureMessages: [message])
        let failed = XcresultTestCase(identifierURL: "",
                                      identifier: "",
                                      name: "b()",
                                      result: "Failed",
                                      failureMessages: [message])

        // When/Then: neither counts as a passed test's warning.
        #expect(rescued.warningsOnPass.isEmpty)
        #expect(failed.warningsOnPass.isEmpty)
    }

    @Test("the console names how many passed tests recorded warnings, then each, bounded")
    func passedTestWarningLines() {
        // Given: one passed test with a located warning, in a bundle at the repository root.
        let warned = XcresultTestCase(
            identifierURL: "test://com.apple.xcode/Example/ExampleUITests/LaunchTests/opensTheList()",
            identifier: "LaunchTests/opensTheList()",
            name: "opensTheList()",
            result: "Passed",
            runtimeWarnings: [XcresultFailureMessage(message: "XCTFail: no list",
                                                     file: "/repo/UITests/LaunchTests.swift",
                                                     line: 12)]
        )
        let results = TestRunResults(bundle: XcresultTestCases([warned]), report: nil, repositoryRoot: "/repo")

        // When: the console lines are built.
        let lines = TestRunConsoleLines(results: results).passedTestWarningLines

        // Then: the count line, then the test, its message and its place.
        #expect(lines == [
            "⚠︎ 1 passed test recorded 1 warning (a warning does not fail a test):",
            "  ⚠︎ ExampleUITests.LaunchTests opensTheList() — XCTFail: no list — UITests/LaunchTests.swift:12"
        ])
    }

    // MARK: - The relaunched runner

    @Test("the raw log's relaunch lines are counted")
    func relaunchesCounted() {
        // Given: a log in which xcodebuild relaunched the runner twice.
        let marker = XcodebuildRunnerRelaunch.marker + "; summary will include totals from previous launches."
        let log = "Test Suite 'All tests' started\n\(marker)\nTest Case passed\n\(marker)\n** TEST FAILED **\n"

        // When/Then: two relaunches; a log without the line has none.
        #expect(XcodebuildRunnerRelaunch.count(inLog: log) == 2)
        #expect(XcodebuildRunnerRelaunch.count(inLog: "** TEST SUCCEEDED **\n") == 0)
    }

    @Test("after a relaunch the mismatch line names it, and a relaunch line prints, mismatch or not")
    func relaunchLines() {
        // Given: one failure in the bundle, two in xcsift's count, and one relaunch.
        let failed = XcresultTestCase(identifierURL: "test://com.apple.xcode/Example/ExampleUITests/LaunchTests/a()",
                                      identifier: "LaunchTests/a()",
                                      name: "a()",
                                      result: "Failed")
        let results = TestRunResults(bundle: XcresultTestCases([failed]),
                                     report: XcsiftTestReport(failedCount: 2),
                                     repositoryRoot: "/repo")
        let agreeing = TestRunResults(bundle: XcresultTestCases([failed]),
                                      report: XcsiftTestReport(failedCount: 1),
                                      repositoryRoot: "/repo")

        // When: the console lines are built with the relaunch.
        let console = TestRunConsoleLines(results: results, runnerRelaunches: 1)
        let agreed = TestRunConsoleLines(results: agreeing, runnerRelaunches: 1)

        // Then: the mismatch line says why and which figure to trust; the relaunch line prints either way.
        #expect(console.disagreementWarning == "⚠︎ xcsift counted 2 failed tests; the result bundle records 1 — "
            + "the test runner was relaunched once and the tests after the failing one ran again; the result "
            + "bundle's figure is the one to trust")
        #expect(agreed.disagreementWarning == nil)
        #expect(agreed.relaunchWarning == "⚠︎ the test runner was relaunched once after an unexpected exit, crash "
            + "or test timeout; the tests after the one it stopped in ran again in a new runner")
        #expect(TestRunConsoleLines(results: agreeing).relaunchWarning == nil)
    }

    // MARK: - Near allowance, the device line, the plan's configuration

    @Test("near allowance says no test ran when the bundle records none")
    func nearAllowanceWithNoTest() {
        // Given: the default allowance, an empty xcsift report, and a bundle with no test.
        let check = NearAllowanceCheck(defaultAllowance: 120)

        // When/Then: the line does not read as a check passed; a bundle with tests changes nothing.
        #expect(check.warningLines(for: XcsiftTestReport(), recordedTests: 0) == ["▶ near allowance: no test ran"])
        #expect(check.warningLines(for: XcsiftTestReport(), recordedTests: 3)
            == ["✓ near allowance: no passing test over 84 s (70 % of the 120 s default allowance)"])
    }

    @Test("the device line says whether the run booted the device or found it running")
    func bootState() {
        // Given/When/Then: on a direct run each boot outcome reads true, and the device stays running.
        #expect(TestDeviceBootPolicy.bootState(.alreadyBooted, use: .direct) == "was already running")
        #expect(TestDeviceBootPolicy.bootState(.booted, use: .direct) == "booted by this run, left running")
        #expect(TestDeviceBootPolicy.deviceLine(.booted, use: .direct)
            == "▶ device: booted by this run, left running (a direct run — xcodebuild leaves a device it did "
            + "not boot running)")
    }

    @Test("on a run whose plan decides parallelism the device line does not promise the device stays running")
    func planDecidedDeviceLine() {
        // Given: a `-testPlan` run with no typed parallelism, whose plan may test on clones, for which
        // xcodebuild may shut the original device down.
        let use = TestDeviceBootPolicy.DeviceUse.planDecides

        // When: the line is built for each boot outcome.
        let booted = TestDeviceBootPolicy.deviceLine(.booted, use: use)
        let running = TestDeviceBootPolicy.deviceLine(.alreadyBooted, use: use)

        // Then: neither says "left running", and both say why the device may be shut down.
        let reason = "(the test plan decides parallelism — a plan that tests in parallel runs on clones, and "
            + "xcodebuild may shut this device down to clone it)"
        #expect(booted == "▶ device: booted by this run \(reason)")
        #expect(running == "▶ device: was already running \(reason)")
    }

    @Test("a UITests run stops before the device when the plan lacks the platform's configuration")
    func missingConfigurationStops() throws {
        // Given: a UITests plan with only the Mac's configuration, and one with both.
        let macOnly = try TestPlanFile(name: "UITests", json: #"""
        {"configurations":[{"name":"NoScreenCapture","options":{}}],"defaultOptions":{},"testTargets":[],"version":1}
        """#)
        let both = try TestPlanFile(name: "UITests", json: #"""
        {"configurations":[{"name":"NoScreenCapture","options":{}},{"name":"ScreenCapture","options":{}}],
         "defaultOptions":{},"testTargets":[],"version":1}
        """#)
        let arguments = ["-testPlan", "UITests"]
        func refusal(_ platform: Platform, _ arguments: [String], _ plan: TestPlanFile?) -> String? {
            UITestCaptureConfiguration.missingConfigurationRefusal(platform: platform,
                                                                   arguments: arguments,
                                                                   planFile: plan)
        }

        // When/Then: an iOS run of the Mac-only plan stops, naming the configuration and where to look.
        #expect(refusal(.iOS, arguments, macOnly)
            == "UITests.xctestplan has no ScreenCapture configuration, which armador test ios selects on every "
            + "run of the plan; nothing was created or booted. Add it as armador's conventions page says "
            + "(app-conventions § 4.3) and run armador check-test-plans")
        // A macOS run, a plan with both, another plan and an unread plan go on.
        #expect(refusal(.macOS, arguments, macOnly) == nil)
        #expect(refusal(.iOS, arguments, both) == nil)
        #expect(refusal(.iOS, ["-testPlan", "Logic"], macOnly) == nil)
        #expect(refusal(.iOS, arguments, nil) == nil)
    }
}
