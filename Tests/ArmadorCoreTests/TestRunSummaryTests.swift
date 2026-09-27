//
//  TestRunSummaryTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
                         timing: TestLaneTiming? = nil) -> TestRunSummary {
        TestRunSummary(timing: timing ?? self.timing,
                       scheme: "ExampleApp-Tests",
                       status: status,
                       report: report,
                       nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                       slowThreshold: slowThreshold,
                       repositoryRoot: "/repo")
    }

    @Test("A green run with nothing to report: heading, counts, timing, the no-near-allowance line, the evidence")
    func emptyGreenRun() {
        // Given: a green run whose xcsift document lists no failures, flaky or slow tests.
        let markdown = summary(status: .success, report: XcsiftTestReport(passedCount: 1694, testTime: 18.335)).markdown

        // When / Then: the whole document is the short form, with no empty sections.
        #expect(markdown == """
        ### ✓ success — Unit-macOS · macos

        Scheme `ExampleApp-Tests` — **1694 passed · 0 failed**

        Timing: tests 18.3 s · wall 312.4 s · outside tests 294.1 s

        Near the per-test allowance: none (no passing test over 84 s (70 % of the 120 s default allowance)).

        _The index, not the evidence: triage from `build/TestResults-Unit-macOS.xcresult` and `build/xcodebuild-Unit-macOS.log`._

        """)
    }

    @Test("A red run tables every failure with its message and a repository-relative file:line")
    func redRun() {
        // Given: a failed run with one assertion failure whose message carries a pipe and a newline.
        let report = XcsiftTestReport(passedCount: 10,
                                      failedCount: 1,
                                      failedTests: [.init(test: "ApplicationUITests.DetailWindowUITests test3DTab",
                                                          message: "audit found 72 issue(s) | first:\nlabel",
                                                          file: "/repo/Projects/Application/UITests/X.swift",
                                                          line: 296)])

        // When: it is rendered.
        let markdown = summary(status: .failed, report: report).markdown

        // Then: the heading says failed, and the row is escaped so it cannot break the table.
        #expect(markdown.hasPrefix("### ❌ failed — Unit-macOS · macos\n"))
        #expect(markdown.contains("**10 passed · 1 failed**"))
        #expect(markdown.contains("**Failed tests (1)**\n\n| Test | Message | Location |\n|---|---|---|\n"))
        #expect(markdown.contains(
            "| ApplicationUITests.DetailWindowUITests test3DTab | audit found 72 issue(s) \\| first: label "
                + "| Projects/Application/UITests/X.swift:296 |"
        ))
    }

    @Test("A red run with no xcsift document says so, reports test time as unknown, and makes no allowance claim")
    func runWithoutDocument() {
        // Given: a failed run whose raw log gave no xcsift document at all.
        let empty = TestLaneTiming(label: "UITests", platform: "ios", testTime: nil, wallTime: 900)

        // When: it is rendered.
        let markdown = summary(status: .failed, report: nil, timing: empty).markdown

        // Then: the status, the missing summary and the unknown test time are all stated.
        #expect(markdown.hasPrefix("### ❌ failed — UITests · ios\n"))
        #expect(markdown.contains("**no xcsift summary** — the raw log was empty or unreadable"))
        #expect(markdown.contains(
            "Timing: tests n/a (no .xcresult test time, and xcsift reported no test_time) · wall 900.0 s · outside tests n/a"
        ))
        #expect(!markdown.contains("Near the per-test allowance"), "no document, so no near-allowance claim either way")
    }

    @Test("A red build tables its compiler errors with a repository-relative file:line, before any test list")
    func buildErrorsListed() {
        // Given: a compile failure — no test ran — with one compiler error and one tool error with no location.
        let report = XcsiftTestReport(buildErrors: [
            .init(message: "cannot find 'undefinedThing' in scope",
                  file: "/repo/Projects/SampleCoreKit/Sources/Widget.swift",
                  line: 10),
            .init(message: "linker command failed | exit 1", file: "clang")
        ])

        // When: it is rendered.
        let markdown = summary(status: .failed, report: report).markdown

        // Then: the counts still say nothing ran, and the section right after them says why.
        #expect(markdown.contains(
            "**0 passed · 0 failed**\n\nTiming: tests 18.3 s · wall 312.4 s · outside tests 294.1 s\n\n"
                + "**Build errors (2)**\n\n| Message | Location |\n|---|---|\n"
                + "| cannot find 'undefinedThing' in scope | Projects/SampleCoreKit/Sources/Widget.swift:10 |\n"
                + "| linker command failed \\| exit 1 | clang |\n\n"
        ))
        #expect(!markdown.contains("more — the full list is in the raw log"), "two errors are under the cap")
    }

    @Test("A run with no build errors renders no build-errors section")
    func noBuildErrorsNoSection() {
        // Given: a red run whose failures are test failures, not build errors.
        let report = XcsiftTestReport(passedCount: 3, failedCount: 1, failedTests: [.init(test: "Mod.Suite testX")])

        // When: it is rendered.
        let markdown = summary(status: .failed, report: report).markdown

        // Then: there is no build-errors heading.
        #expect(!markdown.contains("Build errors"))
    }

    @Test("More build errors than the cap are truncated to the first twenty, with the rest counted")
    func buildErrorsCapped() {
        // Given: 23 compiler errors, one per line of one file.
        let errors = (1 ... 23).map { (index: Int) in
            XcsiftTestReport.BuildError(message: "error \(index)", file: "/repo/Projects/M/Sources/F.swift", line: index)
        }

        // When: it is rendered.
        let markdown = summary(status: .failed, report: XcsiftTestReport(buildErrors: errors)).markdown

        // Then: the heading counts all 23, the table stops at the 20th, and a line states the 3 left out.
        #expect(TestRunSummary.buildErrorLimit == 20)
        #expect(markdown.contains("**Build errors (23)**"))
        #expect(markdown.contains("| error 20 | Projects/M/Sources/F.swift:20 |\n\n+3 more — the full list is in the raw log\n"))
        #expect(!markdown.contains("| error 21 |"), "the 21st error is past the cap")
    }

    @Test("Flaky tests are listed as a finding even on a green run; with no bundle they are marked unconfirmed")
    func flakyTestsListed() {
        // Given: a green run whose one failure xcsift says was rescued by a retry, and no bundle read.
        let report = XcsiftTestReport(passedCount: 2,
                                      failedCount: 1,
                                      failedTests: [.init(test: "Mod.Suite testX")],
                                      flakyTests: ["Mod.Suite testX"])

        // When: it is rendered.
        let markdown = summary(status: .success, report: report).markdown

        // Then: the rescued test has its own section, marked as xcsift's word only.
        #expect(markdown.contains(
            "**Flaky tests (1)** — failed, then passed on a retry\n\n- Mod.Suite testX (unconfirmed — xcsift only)\n"
        ))
    }

    @Test("TC-104: a flaky name the bundle contradicts is not listed as flaky, and the summary says why")
    func contradictedFlakyNotListed() throws {
        // Given: xcsift's real listing of TC-87's expected-failure test, and the UI pass's bundle.
        let name = XcresultFixtures.cascadeXcsiftName
        let report = XcsiftTestReport(passedCount: 10, failedCount: 2, flakyTests: [name])
        let bundle = try #require(XcresultTestCases(testsJSON: Data(XcresultFixtures.uiLaneExpectedFailure.utf8)))
        let rendered = TestRunSummary(timing: timing,
                                      scheme: "ExampleApp-Tests",
                                      status: .success,
                                      report: report,
                                      nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                                      slowThreshold: 1,
                                      repositoryRoot: "/repo",
                                      flaky: FlakyTestReconciliation(xcsiftFlakyTests: [name], bundle: bundle))

        // When: it is rendered.
        let markdown = rendered.markdown

        // Then: no flaky section, one "not flaky" line naming the test and the reason.
        #expect(!markdown.contains("**Flaky tests"))
        #expect(markdown.contains("Not flaky, though xcsift listed it — the `.xcresult` records no failed attempt beside "
                + "a passing one (an `XCTExpectFailure` expected failure reads as a failure to xcsift, TC-104): `\(name)`\n"))
    }

    @Test("Re-pressed segments get their own section after the flaky tests")
    func rePressedSection() {
        // Given: a green UI run whose scan found one re-pressed test.
        let scan = RePressScan(uiTestCount: 12, scannedCount: 12, rePressed: [.init(test: "T.C testMode", extraPresses: 1)])
        let rendered = TestRunSummary(timing: timing,
                                      scheme: "ExampleApp-Tests",
                                      status: .success,
                                      report: XcsiftTestReport(passedCount: 12),
                                      nearAllowance: NearAllowanceCheck(defaultAllowance: 120),
                                      slowThreshold: 1,
                                      repositoryRoot: "/repo",
                                      rePressScan: scan)

        // When / Then: the section lists the test and its press count.
        #expect(rendered.markdown.contains(
            "**Re-pressed segments (1)** — a segment press that did not commit, repeated inside one attempt (TC-89)\n\n"
                + "- T.C testMode — 1 extra press\n"
        ))
    }

    @Test("Near-allowance tests are listed with their share of the allowance")
    func nearAllowanceListed() {
        // Given: a green run with one passing test at 101.2 s.
        let report = XcsiftTestReport(passedCount: 1, slowTests: [.init(test: "Suite testSlow", duration: 101.2)])

        // When: it is rendered.
        let markdown = summary(status: .success, report: report).markdown

        // Then: the test appears under the near-allowance heading.
        #expect(markdown.contains(
            "**Near the per-test allowance (1)** — passing tests over 84 s (70 % of the 120 s default allowance)\n\n"
                + "- Suite testSlow — 101.2 s, 84 % of the allowance\n"
        ))
    }

    @Test("Slow tests are filtered back to the user's threshold and capped at the slowest twenty")
    func slowTestsCapped() {
        // Given: 25 tests between 1.5 s and 25.5 s, plus one at 0.5 s the internal pass may have listed.
        let slow = (1 ... 25).map { XcsiftTestReport.TimedTest(test: "t\($0)", duration: Double($0) + 0.5) }
            + [XcsiftTestReport.TimedTest(test: "fast", duration: 0.5)]
        let rendered = summary(status: .success, report: XcsiftTestReport(passedCount: 26, slowTests: slow))

        // When: the slow list is computed and rendered.
        let markdown = rendered.markdown

        // Then: the 0.5 s test is not slow at 1 s, and the table shows the 20 slowest of 25.
        #expect(rendered.slowTests.count == 25)
        #expect(markdown.contains("**Slow tests** — the 20 slowest of 25 over 1.0 s"))
        #expect(markdown.contains("| t25 | 25.5 s |"))
        #expect(!markdown.contains("| t5 | 5.5 s |"), "the 21st slowest is past the cap")
        #expect(!markdown.contains("| fast |"))
    }

    @Test("A zero slow threshold switches the slow section off")
    func slowListingOff() {
        // Given: `--slow-threshold 0` and a report that still carries slow tests from the internal pass.
        let report = XcsiftTestReport(passedCount: 1, slowTests: [.init(test: "slow", duration: 90)])

        // When: it is rendered.
        let rendered = summary(status: .success, report: report, slowThreshold: 0)

        // Then: no slow section — but the near-allowance warning is independent of it.
        #expect(rendered.slowTests.isEmpty)
        #expect(!rendered.markdown.contains("**Slow tests"))
        #expect(rendered.markdown.contains("**Near the per-test allowance (1)**"))
    }
}
