//
//  TestRunSummaryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunSummary")
struct TestRunSummaryTests {
    private let timing = TestLaneTiming(label: "Unit-macOS", platform: "macos", testTime: 18.335, wallTime: 312.44)

    private func summary(status: TestLaneStatus,
                         report: XcsiftTestReport?,
                         slowThreshold: Double = 1,
                         timing: TestLaneTiming? = nil,
                         bundle: XcresultTestCases? = nil) -> TestRunSummary {
        TestRunSummary(timing: timing ?? self.timing,
                       scheme: "ExampleApp-Tests",
                       status: status,
                       report: report,
                       nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                       slowThreshold: slowThreshold,
                       repositoryRoot: "/repo",
                       bundle: bundle)
    }

    /// The summary's Markdown as rendered from its record after a JSON round trip — the record a run
    /// writes as `TestRun-<label>.json` and the document it renders as `TestSummary-<label>.md`. The
    /// round trip must change nothing, so every expectation below pins the record-rendered bytes too.
    private func rendered(_ summary: TestRunSummary) throws -> String {
        let data = try ArmadorJSON.data(summary.record)
        let decoded = try ArmadorJSON.decoder().decode(TestRunRecord.self, from: data)
        #expect(decoded == summary.record, "the record survives its JSON round trip")
        #expect(decoded.markdown == summary.markdown, "the decoded record renders the same bytes")
        return decoded.markdown
    }

    @Test("A green run with nothing to report: heading, the bundle's counts, timing, the no-near-allowance line, the evidence")
    func emptyGreenRun() throws {
        // Given: a green run whose bundle holds three passes and whose xcsift document lists nothing else.
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultResultFixtures.greenUnitLane.utf8)))
        let report = XcsiftTestReport(passedCount: 3, testTime: 18.335)

        // When: it is rendered.
        let markdown = try rendered(summary(status: .success, report: report, bundle: bundle))

        // Then: the whole document is the short form, with no empty sections and xcsift's figures marked.
        #expect(markdown == """
        ### ✓ success — Unit-macOS · macos

        Scheme `ExampleApp-Tests` — **3 passed · 0 failed** · 0 skipped · 0 expected failures

        Timing: tests 18.3 s · wall 312.4 s · outside tests 294.1 s

        Near the per-test allowance: none (no passing test over 84 s (70 % of the 120 s default allowance)) — \
        from xcsift's reading of the raw log.

        _The index, not the evidence: triage from `build/TestResults-Unit-macOS.xcresult` and `build/xcodebuild-Unit-macOS.log`._

        """)
    }

    @Test("Over the whole 3D UI bundle the expected failure is not in the Failed table, though xcsift counted it")
    func uiLane3DExpectedFailureNotFailed() throws {
        // Given: the real 3D UI pass's twelve-test tree, and xcsift's reading of that run (2 failed).
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultResultFixtures.uiLane3D.utf8)))
        let name = XcresultFixtures.cascadeXcsiftName
        let report = XcsiftTestReport(passedCount: 10,
                                      failedCount: 2,
                                      failedTests: [.init(test: name), .init(test: name)],
                                      flakyTests: [name])

        // When: the summary is rendered from the bundle.
        let markdown = try rendered(summary(status: .success, report: report, bundle: bundle))

        // Then: the bundle summary's counts (11 / 0 / 0 / 1), no Failed table, the test listed as expected.
        #expect(markdown.contains("Scheme `ExampleApp-Tests` — **11 passed · 0 failed** · 0 skipped · 1 expected failure\n"))
        #expect(!markdown.contains("**Failed tests"))
        #expect(markdown.contains(
            "**Expected failures (1)** — an `XCTExpectFailure` / `withKnownIssue` issue, not a failure\n\n"
                + "- \(name) — iOS 27: XCUITest delivers only the first .menu Picker activation per run — TC-87\n"
        ))
        #expect(!markdown.contains("from the log — result bundle unreadable"), "every figure came from the bundle")
    }

    @Test("Bundle unreadable: xcsift's failed list is tabled, marked, with message and a repository-relative file:line")
    func redRunWithoutBundle() throws {
        // Given: a failed run with no readable bundle and one xcsift failure whose message carries a pipe and a newline.
        let report = XcsiftTestReport(passedCount: 10,
                                      failedCount: 1,
                                      failedTests: [.init(test: "ApplicationUITests.DetailWindowUITests test3DTab",
                                                          message: "audit found 72 issue(s) | first:\nlabel",
                                                          file: "/repo/Projects/Application/UITests/X.swift",
                                                          line: 296)])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: report))

        // Then: the heading says failed, both figures are marked as the log's, and the row is escaped.
        #expect(markdown.hasPrefix("### ❌ failed — Unit-macOS · macos\n"))
        #expect(markdown.contains("**10 passed · 1 failed** (from the log — result bundle unreadable)"))
        #expect(markdown.contains("**Failed tests (1)** (from the log — result bundle unreadable)\n\n"
                + "| Test | Message | Location | Duration |\n|---|---|---|---|\n"))
        #expect(markdown.contains(
            "| ApplicationUITests.DetailWindowUITests test3DTab | audit found 72 issue(s) \\| first: label "
                + "| Projects/Application/UITests/X.swift:296 |  |"
        ))
    }

    @Test("A red run with neither a bundle nor an xcsift document says so, test time unknown, no allowance claim")
    func runWithoutDocument() throws {
        // Given: a failed run whose raw log gave no xcsift document at all, and no readable bundle.
        let empty = TestLaneTiming(label: "UITests", platform: "ios", testTime: nil, wallTime: 900)

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: nil, timing: empty))

        // Then: the status, the missing results and the unknown test time are all stated.
        #expect(markdown.hasPrefix("### ❌ failed — UITests · ios\n"))
        #expect(markdown.contains("**no test results** — the `.xcresult` was unreadable and the raw log gave no xcsift summary"))
        #expect(markdown.contains(
            "Timing: tests n/a (no .xcresult test time, and xcsift reported no test_time) · wall 900.0 s · outside tests n/a"
        ))
        #expect(!markdown.contains("Near the per-test allowance"), "no document, so no near-allowance claim either way")
    }

    @Test("A red build tables its compiler errors with a repository-relative file:line, before any test list")
    func buildErrorsListed() throws {
        // Given: a compile failure — no test ran — with one compiler error and one tool error with no location.
        let report = XcsiftTestReport(buildErrors: [
            .init(message: "cannot find 'undefinedThing' in scope",
                  file: "/repo/Projects/SampleCoreKit/Sources/Widget.swift",
                  line: 10),
            .init(message: "linker command failed | exit 1", file: "clang")
        ])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: report))

        // Then: the counts still say nothing ran, and the section right after them says why, from the log,
        // labelled as the unreadable-bundle fallback.
        let expected = [
            "**0 passed · 0 failed** (from the log — result bundle unreadable)\n\n",
            "Timing: tests 18.3 s · wall 312.4 s · outside tests 294.1 s\n\n",
            "**Build errors (2)** — from xcsift's reading of the raw log; ",
            "result bundle unreadable, so the failed build is inferred from the log\n\n",
            "| Message | Location |\n|---|---|\n",
            "| cannot find 'undefinedThing' in scope | Projects/SampleCoreKit/Sources/Widget.swift:10 |\n",
            "| linker command failed \\| exit 1 | clang |\n\n"
        ].joined()
        #expect(markdown.contains(expected))
        #expect(!markdown.contains("more — the full list is in the raw log"), "two errors are under the cap")
    }

    @Test("A run with no build errors renders no build-errors section")
    func noBuildErrorsNoSection() throws {
        // Given: a red run whose failures are test failures, not build errors.
        let report = XcsiftTestReport(passedCount: 3, failedCount: 1, failedTests: [.init(test: "Mod.Suite testX")])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: report))

        // Then: there is no build-errors heading.
        #expect(!markdown.contains("Build errors"))
    }

    @Test("More build errors than the cap are truncated to the first twenty, with the rest counted")
    func buildErrorsCapped() throws {
        // Given: 23 compiler errors, one per line of one file.
        let errors = (1 ... 23).map { (index: Int) in
            XcsiftTestReport.BuildError(message: "error \(index)", file: "/repo/Projects/M/Sources/F.swift", line: index)
        }

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: XcsiftTestReport(buildErrors: errors)))

        // Then: the heading counts all 23, the table stops at the 20th, and a line states the 3 left out.
        #expect(TestRunSummary.buildErrorLimit == 20)
        #expect(markdown.contains("**Build errors (23)**"))
        #expect(markdown.contains("| error 20 | Projects/M/Sources/F.swift:20 |\n\n+3 more — the full list is in the raw log\n"))
        #expect(!markdown.contains("| error 21 |"), "the 21st error is past the cap")
    }

    @Test("A green build with one failed UI test: the assertion is in the Failed table and there is no Build errors section")
    func greenBuildFailedTestNoBuildErrors() throws {
        // Given: the real visionOS UI-lane shape — the bundle records a pass and the failed test, and xcsift
        // listed that test's XCTest assertion line under errors[] as well.
        let assertion = BuildErrorFixtures.assertionMessage
        let report = XcsiftTestReport(passedCount: 1,
                                      failedCount: 1,
                                      buildErrors: [.init(message: BuildErrorFixtures.xcsiftErrorMessage,
                                                          file: BuildErrorFixtures.file,
                                                          line: 531)])
        let bundle = XcresultTestCases([
            XcresultTestCase(identifierURL: "",
                             identifier: "AppLaunchUITests/testAppLaunchesAndShowsEntry()",
                             name: "testAppLaunchesAndShowsEntry()",
                             result: XcresultTestCase.passedResult),
            XcresultTestCase(identifierURL: "",
                             identifier: "DetailWindowUITests/\(BuildErrorFixtures.testMethod)()",
                             name: "\(BuildErrorFixtures.testMethod)()",
                             result: XcresultTestCase.failedResult,
                             duration: 30.2,
                             failureMessages: [.init(message: assertion, file: BuildErrorFixtures.file, line: 531)])
        ])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: report, bundle: bundle))

        // Then: the failure is tabled once, as a failed test, and never as a build error.
        #expect(!markdown.contains("Build errors"), "the bundle records tests, so the build compiled")
        #expect(markdown.contains("**Failed tests (1)**\n"))
        #expect(markdown.components(separatedBy: "XCTAssertGreaterThan failed").count == 2, "the assertion appears once")
    }

    @Test("A compile failure — a readable bundle with no tests — shows its build errors, marked as a failed build")
    func compileFailureShowsBuildErrors() throws {
        // Given: a bundle that recorded no test, and xcsift's one compiler error.
        let report = XcsiftTestReport(buildErrors: [
            .init(message: "cannot find 'undefinedThing' in scope",
                  file: "/repo/Projects/SampleCoreKit/Sources/Widget.swift",
                  line: 10)
        ])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: report, bundle: XcresultTestCases([])))

        // Then: the section lists the error, saying the bundle confirms the build failed.
        let expected = [
            "**Build errors (1)** — from xcsift's reading of the raw log; the result bundle records no test, ",
            "so the build failed\n\n| Message | Location |\n|---|---|\n",
            "| cannot find 'undefinedThing' in scope | Projects/SampleCoreKit/Sources/Widget.swift:10 |\n\n"
        ].joined()
        #expect(markdown.contains(expected))
    }

    @Test("Bundle unreadable: the build errors are shown, labelled as inferred from the log, without the test assertion")
    func unreadableBundleLabelledFallback() throws {
        // Given: no readable bundle, and xcsift's errors[] holding a compiler error and a test's XCTest assertion.
        let report = XcsiftTestReport(buildErrors: [
            .init(message: BuildErrorFixtures.xcsiftErrorMessage, file: BuildErrorFixtures.file, line: 531),
            .init(message: "linker command failed with exit code 1", file: "clang")
        ])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .failed, report: report))

        // Then: the labelled fallback lists the linker error only.
        let expected = [
            "**Build errors (1)** — from xcsift's reading of the raw log; result bundle unreadable, ",
            "so the failed build is inferred from the log\n\n| Message | Location |\n|---|---|\n",
            "| linker command failed with exit code 1 | clang |\n\n"
        ].joined()
        #expect(markdown.contains(expected))
        #expect(!markdown.contains("XCTAssertGreaterThan"), "a test assertion is never a build error")
    }

    @Test("Flaky tests are listed as a finding even on a green run; with no bundle they are marked unconfirmed")
    func flakyTestsListed() throws {
        // Given: a green run whose one failure xcsift says was rescued by a retry, and no bundle read.
        let report = XcsiftTestReport(passedCount: 2,
                                      failedCount: 1,
                                      failedTests: [.init(test: "Mod.Suite testX")],
                                      flakyTests: ["Mod.Suite testX"])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .success, report: report))

        // Then: the rescued test has its own section, marked as xcsift's word only.
        #expect(markdown.contains(
            "**Flaky tests (1)** — failed, then passed on a retry\n\n- Mod.Suite testX (unconfirmed — xcsift only)\n"
        ))
    }

    @Test("A flaky name the bundle contradicts is not listed as flaky, and the summary says why")
    func contradictedFlakyNotListed() throws {
        // Given: xcsift's real listing of an expected-failure test as flaky, and the UI pass's bundle.
        let name = XcresultFixtures.cascadeXcsiftName
        let report = XcsiftTestReport(passedCount: 10, failedCount: 2, flakyTests: [name])
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultFixtures.uiLaneExpectedFailure.utf8)))
        let built = TestRunSummary(timing: timing,
                                   scheme: "ExampleApp-Tests",
                                   status: .success,
                                   report: report,
                                   nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                                   slowThreshold: 1,
                                   repositoryRoot: "/repo",
                                   flaky: FlakyTestReconciliation(xcsiftFlakyTests: [name], bundle: bundle))

        // When: it is rendered.
        let markdown = try rendered(built)

        // Then: no flaky section, one "not flaky" line naming the test and the reason.
        #expect(!markdown.contains("**Flaky tests"))
        #expect(markdown.contains("Not flaky, though xcsift listed it — the `.xcresult` records no failed attempt beside "
                + "a passing one (an `XCTExpectFailure` expected failure reads as a failure to xcsift): `\(name)`\n"))
    }

    @Test("Near-allowance tests are listed with their share of the allowance")
    func nearAllowanceListed() throws {
        // Given: a green run with one passing test at 101.2 s.
        let report = XcsiftTestReport(passedCount: 1, slowTests: [.init(test: "Suite testSlow", duration: 101.2)])

        // When: it is rendered.
        let markdown = try rendered(summary(status: .success, report: report))

        // Then: the test appears under the near-allowance heading.
        #expect(markdown.contains(
            "**Near the per-test allowance (1)** — passing tests over 84 s (70 % of the 120 s default allowance), "
                + "from xcsift's reading of the raw log\n\n"
                + "- Suite testSlow — 101.2 s, 84 % of the 120 s default allowance\n"
        ))
    }

    @Test("Slow tests are filtered back to the user's threshold and capped at the slowest twenty")
    func slowTestsCapped() throws {
        // Given: 25 tests between 1.5 s and 25.5 s, plus one at 0.5 s the internal pass may have listed.
        let slow = (1 ... 25).map { XcsiftTestReport.TimedTest(test: "t\($0)", duration: Double($0) + 0.5) }
            + [XcsiftTestReport.TimedTest(test: "fast", duration: 0.5)]
        let built = summary(status: .success, report: XcsiftTestReport(passedCount: 26, slowTests: slow))

        // When: the slow list is computed and rendered.
        let markdown = try rendered(built)

        // Then: the 0.5 s test is not slow at 1 s, and the table shows the 20 slowest of 25.
        #expect(built.slowTests.count == 25)
        #expect(built.record.slowTestCount == 25 && built.record.slowTests.count == 20, "the record keeps the shown 20")
        #expect(markdown.contains("**Slow tests** — the 20 slowest of 25 over 1.0 s, from xcsift's reading of the raw log"))
        #expect(markdown.contains("| t25 | 25.5 s |"))
        #expect(!markdown.contains("| t5 | 5.5 s |"), "the 21st slowest is past the cap")
        #expect(!markdown.contains("| fast |"))
    }

    @Test("A zero slow threshold switches the slow section off")
    func slowListingOff() throws {
        // Given: `--slow-threshold 0` and a report that still carries slow tests from the internal pass.
        let report = XcsiftTestReport(passedCount: 1, slowTests: [.init(test: "slow", duration: 90)])

        // When: it is rendered.
        let built = summary(status: .success, report: report, slowThreshold: 0)
        let markdown = try rendered(built)

        // Then: no slow section — but the near-allowance warning is independent of it.
        #expect(built.slowTests.isEmpty)
        #expect(!markdown.contains("**Slow tests"))
        #expect(markdown.contains("**Near the per-test allowance (1)**"))
    }
}
