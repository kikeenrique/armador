//
//  TestRunRecordTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunRecord")
struct TestRunRecordTests {
    private let timing = TestLaneTiming(label: "Logic", platform: "macos", testTime: 18.335, wallTime: 312.44)
    private let started = Date(timeIntervalSince1970: 1_790_000_000)
    private let ended = Date(timeIntervalSince1970: 1_790_000_312)

    private func summary(status: TestLaneStatus,
                         report: XcsiftTestReport?,
                         bundle: XcresultTestCases?,
                         context: TestRunContext? = nil) -> TestRunSummary {
        TestRunSummary(timing: timing,
                       scheme: "ExampleApp-Tests",
                       status: status,
                       report: report,
                       nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                       slowThreshold: 1,
                       repositoryRoot: "/repo",
                       flaky: FlakyTestReconciliation(xcsiftFlakyTests: report?.flakyTests ?? [], bundle: bundle),
                       bundle: bundle,
                       context: context ?? TestRunContext(sessionID: "session-1",
                                                          startedAt: started,
                                                          endedAt: ended,
                                                          testPlan: "Logic"))
    }

    private func roundTrip(_ record: TestRunRecord) throws -> TestRunRecord {
        try ArmadorJSON.decoder().decode(TestRunRecord.self, from: ArmadorJSON.data(record))
    }

    /// passed, failed, skipped, expected failures, other — `nil` where the record does not know.
    private func figures(_ counts: TestRunRecord.Counts?) -> [Int?] {
        guard let counts else {
            return []
        }
        return [counts.passed, counts.failed, counts.skipped, counts.expectedFailures, counts.other]
    }

    @Test("A record encodes with schema version 1 and UTC ISO-8601 dates, and decodes back to itself")
    func encodeDecode() throws {
        // Given: a green run's record with a session, a plan and whole-second start and end times.
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultResultFixtures.greenUnitLane.utf8)))
        let record = summary(status: .success, report: XcsiftTestReport(passedCount: 3), bundle: bundle).record

        // When: it is encoded and decoded.
        let text = try #require(String(data: ArmadorJSON.data(record), encoding: .utf8))
        let decoded = try roundTrip(record)

        // Then: the document names its version and dates in UTC, and the decoded value is equal.
        #expect(record.schemaVersion == TestRunRecord.currentSchemaVersion && TestRunRecord.currentSchemaVersion == 1)
        #expect(text.contains("\"schemaVersion\" : 1"))
        #expect(text.contains("\"startedAt\" : \"2026-09-21T14:13:20Z\""), "UTC ISO-8601")
        #expect(text.contains("\"sessionID\" : \"session-1\""))
        #expect(text.contains("\"testPlan\" : \"Logic\""))
        #expect(text.hasSuffix("}\n"), "a document ending in a newline")
        #expect(decoded == record)
    }

    @Test("A green bundle-read run records passed, the bundle's counts, the relative evidence paths")
    func greenRecord() throws {
        // Given: the green unit lane's bundle.
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultResultFixtures.greenUnitLane.utf8)))

        // When: the record is built.
        let record = summary(status: .success, report: XcsiftTestReport(passedCount: 3), bundle: bundle).record

        // Then: every figure is the bundle's, and the paths are repository-relative.
        #expect(record.result == .passed && record.status == .success && record.resultsSource == .bundle)
        #expect(figures(record.counts) == [3, 0, 0, 0, 0])
        #expect(record.failures.isEmpty && record.buildErrors.isEmpty)
        #expect(record.xcresultPath == "build/TestResults-Logic.xcresult")
        #expect(record.rawLogPath == "build/xcodebuild-Logic.log")
        #expect(record.wallSeconds == 312.44 && record.testSeconds == 18.335 && record.testTimeSource == .xcresult)
        #expect(record.nearAllowanceChecked && record.nearAllowance.isEmpty, "checked and empty — not the same as not checked")
        #expect(record.slowest.count <= TestRunRecord.slowestLimit)
    }

    @Test("A red run records each failure with its first message, the rest counted, a relative file:line")
    func redRecordFailures() throws {
        // Given: the red probe lane's bundle — 2 passed, 4 failed, 2 skipped, 2 expected failures.
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultResultFixtures.redProbeLane.utf8)))

        // When: the record is built.
        let record = summary(status: .failed, report: nil, bundle: bundle).record

        // Then: the result, counts, failures and expected failures are the bundle's, with no absolute path.
        #expect(record.result == .failed)
        #expect(figures(record.counts) == [2, 4, 2, 2, 0])
        #expect(record.failures.count == 4)
        let twoFailures = try #require(record.failures.first { $0.test.hasSuffix("testTwoFailures") })
        #expect(twoFailures.message == "failed - first failure" && twoFailures.moreMessages == 1)
        #expect(twoFailures.file == "FailProbe/Tests/FailProbeTests/XCTestProbe.swift" && twoFailures.line == 13)
        #expect(record.failures.allSatisfy { !($0.file ?? "").hasPrefix("/") }, "no machine-local path is recorded")
        #expect(record.expectedFailures.map(\.reason) == ["known defect — TC-87 shape", "tracked elsewhere"])
    }

    @Test("A test the bundle ran more than once records its attempts; a confirmed flaky test is listed")
    func attemptsAndFlaky() throws {
        // Given: one test that failed then passed on a retry, and one that failed on both attempts.
        let bundle = XcresultTestCases([
            XcresultTestCase(identifierURL: "test://com.apple.xcode/P/Mod/Suite/testFlaky",
                             identifier: "Suite/testFlaky()",
                             name: "testFlaky()",
                             result: XcresultTestCase.passedResult,
                             attemptResults: ["Failed", "Passed"],
                             duration: 2),
            XcresultTestCase(identifierURL: "test://com.apple.xcode/P/Mod/Suite/testRed",
                             identifier: "Suite/testRed()",
                             name: "testRed()",
                             result: XcresultTestCase.failedResult,
                             attemptResults: ["Failed", "Failed"],
                             duration: 3,
                             failureMessages: [.init(message: "boom", file: "/repo/Projects/Mod/Tests/S.swift", line: 4)])
        ])

        // When: the record is built.
        let record = summary(status: .failed, report: nil, bundle: bundle).record

        // Then: the red test carries its two attempts, the flaky one is confirmed, and slowest is by duration.
        let red = try #require(record.failures.first)
        #expect(record.failures.count == 1)
        #expect(red.test == "Mod.Suite testRed" && red.message == "boom" && red.moreMessages == 0)
        #expect(red.file == "Projects/Mod/Tests/S.swift" && red.line == 4 && red.seconds == 3 && red.attempts == 2)
        #expect(record.flaky.confirmed == ["Mod.Suite testFlaky"] && record.flaky.checkedAgainstBundle)
        #expect(record.slowest.map(\.name) == ["Mod.Suite testRed", "Mod.Suite testFlaky"])
    }

    @Test("An unreadable bundle records unreadable, xcsift's counts with the rest unknown, and renders the same Markdown")
    func unreadableRecord() throws {
        // Given: no bundle, and xcsift's document with one failure and one flaky name.
        let report = XcsiftTestReport(passedCount: 10,
                                      failedCount: 1,
                                      failedTests: [.init(
                                          test: "Mod.Suite testX",
                                          message: "boom",
                                          file: "/repo/P/X.swift",
                                          line: 7
                                      )],
                                      flakyTests: ["Mod.Suite testY"],
                                      slowTests: [.init(test: "Mod.Suite testY", duration: 4)])
        let built = summary(status: .failed, report: report, bundle: nil)

        // When: the record is built and round-tripped.
        let record = try roundTrip(built.record)

        // Then: it says unreadable, keeps what the log knew and only that, and renders byte-identically.
        #expect(record.result == .unreadable && record.status == .failed && record.resultsSource == .log)
        #expect(figures(record.counts) == [10, 1, nil, nil, nil])
        #expect(record.failures.first?.file == "P/X.swift")
        #expect(record.flaky.unconfirmed == ["Mod.Suite testY"] && !record.flaky.checkedAgainstBundle)
        #expect(record.slowest.map(\.name) == ["Mod.Suite testY"], "xcsift's slow list stands in for the bundle")
        #expect(record.markdown == built.markdown)
    }

    @Test("A run with neither a bundle nor an xcsift document records no counts and no near-allowance check")
    func noDocumentRecord() {
        // Given: no bundle and no xcsift document.
        let built = summary(status: .failed, report: nil, bundle: nil)

        // When: the record is built.
        let record = built.record

        // Then: nothing is invented.
        #expect(record.resultsSource == .none && record.counts == nil && record.result == .unreadable)
        #expect(!record.nearAllowanceChecked && record.nearAllowance.isEmpty, "not checked, which is not none near it")
    }

    @Test("A build-for-testing run records that it built only, and its summary says no test ran instead of 0 passed")
    func buildOnlyRecord() throws {
        // Given: a green build-for-testing run — its bundle holds no test.
        let context = TestRunContext(sessionID: "session-1", startedAt: started, endedAt: ended, buildOnly: true)
        let built = summary(status: .success, report: XcsiftTestReport(passedCount: 0), bundle: nil, context: context)

        // When: the record is built, rendered and round-tripped.
        let record = built.record
        let decoded = try roundTrip(record)

        // Then: the record is marked, and the summary names no test count.
        #expect(record.isBuildOnly && record.buildOnly == true)
        #expect(decoded == record)
        #expect(record.markdown.contains(TestRunRecord.buildOnlyText))
        #expect(!record.markdown.contains("0 passed"), "a build is not a run of 0 tests")
    }

    @Test("A warning the run let through is in its record with a relative path, and in its summary; none leaves no key")
    func letThroughWarningIsRecorded() throws {
        // Given: a green build-for-testing run that let one warning through, and one that let none.
        let text = "Projects/App/Assets.xcassets: warning: Could not get trait set for device Watch8,3 with version 27.3"
        func record(_ letThrough: [String]) -> TestRunRecord {
            TestRunSummary(timing: timing,
                           scheme: "ExampleApp-Tests",
                           status: .success,
                           report: XcsiftTestReport(passedCount: 0),
                           nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                           slowThreshold: 1,
                           repositoryRoot: "/repo",
                           bundle: XcresultTestCases([]),
                           letThroughWarnings: letThrough,
                           context: TestRunContext(startedAt: started, endedAt: ended, buildOnly: true)).record
        }

        // When: both records are built, and the first is round-tripped.
        let recorded = record(["/repo/\(text)"])
        let clean = record([])
        let cleanText = try #require(String(data: ArmadorJSON.data(clean), encoding: .utf8))

        // Then: the line is listed as let through, never as a build error; the clean run says nothing of it.
        #expect(recorded.letThroughWarnings == [text])
        #expect(recorded.buildErrors.isEmpty && recorded.result == .passed)
        #expect(try roundTrip(recorded) == recorded)
        #expect(recorded.markdown.contains("**Warnings let through (1)**"))
        #expect(recorded.markdown.contains("- \(text)"))
        #expect(!cleanText.contains("letThroughWarnings"))
        #expect(!clean.markdown.contains("let through"))
    }

    @Test("A run that tests leaves the build-only mark out of its record")
    func runThatTestsHasNoBuildOnlyMark() throws {
        // Given: a green unit lane's run.
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultResultFixtures.greenUnitLane.utf8)))

        // When: its record is built and encoded.
        let record = summary(status: .success, report: XcsiftTestReport(passedCount: 3), bundle: bundle).record
        let text = try #require(String(data: ArmadorJSON.data(record), encoding: .utf8))

        // Then: the mark is absent, not false, so a test run's record carries no extra key.
        #expect(record.buildOnly == nil && !record.isBuildOnly)
        #expect(!text.contains("buildOnly"))
    }

    @Test("CI identity is read from GitHub's run variables when GITHUB_RUN_ID is set, and absent otherwise")
    func ciFromEnvironment() throws {
        // Given: a GitHub step's variables, and a local shell's.
        let github = [
            "GITHUB_RUN_ID": "123",
            "GITHUB_RUN_ATTEMPT": "2",
            "GITHUB_JOB": "ios-ui",
            "GITHUB_WORKFLOW": "PR",
            "GITHUB_SHA": "abc",
            "GITHUB_REF_NAME": "7/merge",
            "GITHUB_HEAD_REF": ""
        ]

        // When: each is read.
        let ci = try #require(TestRunRecord.CIRun(environment: github))

        // Then: the set variables are recorded, the empty one is absent, and a local shell has none.
        #expect(ci.runID == "123" && ci.runAttempt == "2" && ci.job == "ios-ui" && ci.workflow == "PR")
        #expect(ci.sha == "abc" && ci.refName == "7/merge" && ci.headRef == nil)
        #expect(TestRunRecord.CIRun(environment: ["HOME": "/home"]) == nil)
    }

    @Test("The record file sits beside the summary: build/TestRun-<label>.json, build/TestRun.json unlabelled")
    func recordFileName() {
        // Given: the build directory.
        let build = URL(fileURLWithPath: "/repo/build")

        // When/Then: a labelled and the unlabelled run name their record like their summary.
        #expect(TestRunRecord.fileURL(label: "UITests-3D", buildDir: build).lastPathComponent == "TestRun-UITests-3D.json")
        #expect(TestRunRecord.fileURL(label: "", buildDir: build).lastPathComponent == "TestRun.json")
        #expect(TestRunSummaryDestinations(label: "Unit", buildDir: build).record.lastPathComponent
            == "TestRun-Unit.json")
    }

    @Test("The test plan is the value after the last -testPlan the caller forwarded, or absent")
    func planFromArguments() {
        // Given: an invocation builder over forwarded arguments.
        func invocation(_ extra: [String]) -> TestInvocation {
            TestInvocation(scheme: "S",
                           destination: "d",
                           workspace: URL(fileURLWithPath: "/w"),
                           resultBundle: URL(fileURLWithPath: "/b"),
                           parallel: false,
                           workers: nil,
                           defaultAllowance: 120,
                           maximumAllowance: 300,
                           slowThreshold: 1,
                           extraArguments: extra)
        }

        // When/Then: a plan is found by its flag, and a trailing flag with no value or no flag at all is none.
        #expect(invocation(["-testPlan", "Logic", "-only-testing:X"]).testPlan == "Logic")
        #expect(invocation(["-only-testing:X"]).testPlan == nil)
        #expect(invocation(["-testPlan"]).testPlan == nil)
    }
}
