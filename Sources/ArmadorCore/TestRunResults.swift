//
//  TestRunResults.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run summary's test results (TC-106): the counts line, the Failed-tests table and the
//  Expected-failures list, rendered from the lane's `.xcresult` (``XcresultTestCases``, the one bounded
//  read `armador test` already makes for the flaky reconciliation and the re-press scan).
//
//  - Bundle read: counts are passed / failed / skipped / expected failures by each test's final result
//    (``XcresultTestCounts``); the Failed table lists every `Failed` test with its first failure message
//    (and how many more it had), the repository-relative `file:line` of that message, and its duration;
//    an `Expected Failure` test is never in it — it is listed separately with the reason it carried.
//  - Bundle missing or unreadable (a failed compile writes none, a killed run leaves one without an
//    `Info.plist`): xcsift's counts and failed list from the raw log, each marked
//    ``logFallbackNote`` — the summary names a figure's source whenever it is not the bundle.
//  - Neither: says so.
//
//  Pure: every input is injected, and rendering never fails.
//

import Foundation

public struct TestRunResults: Sendable, Equatable {
    /// How a figure taken from xcsift's parse of the raw log is marked.
    public static let logFallbackNote = "(from the log — result bundle unreadable)"

    /// The lane's test cases, or `nil` when the `.xcresult` could not be read.
    public let bundle: XcresultTestCases?
    /// xcsift's document — the fallback source only.
    public let report: XcsiftTestReport?
    /// Stripped from file paths so a location reads `Projects/…:42`.
    public let repositoryRoot: String

    /// `**11 passed · 0 failed** · 0 skipped · 1 expected failure`, or the marked xcsift fallback.
    public var countsText: String {
        if let bundle {
            let counts = XcresultTestCounts(bundle)
            let expected = counts.expectedFailures == 1
                ? "1 expected failure"
                : "\(counts.expectedFailures) expected failures"
            let other = counts.other > 0 ? " · \(counts.other) with another result" : ""
            return "**\(counts.passed) passed · \(counts.failed) failed** · \(counts.skipped) skipped · "
                + expected + other
        }
        if let report {
            return "**\(report.passedCount) passed · \(report.failedCount) failed** \(Self.logFallbackNote)"
        }
        return "**no test results** — the `.xcresult` was unreadable and the raw log gave no xcsift summary"
    }

    /// The Failed-tests table — empty when nothing failed.
    public var failedTestLines: [String] {
        let header = ["| Test | Message | Location | Duration |", "|---|---|---|---|"]
        if let bundle {
            let failed = bundle.all.filter { $0.result == XcresultTestCase.failedResult }
            guard !failed.isEmpty else {
                return []
            }
            return ["**Failed tests (\(failed.count))**", ""] + header + failed.map(bundleRow) + [""]
        }
        guard let failed = report?.failedTests, !failed.isEmpty else {
            return []
        }
        return ["**Failed tests (\(failed.count))** \(Self.logFallbackNote)", ""] + header + failed.map(logRow) + [""]
    }

    /// The tests whose only issues were expected — never failures. Empty without a bundle: xcsift cannot
    /// tell an expected failure from a failure (TC-104).
    public var expectedFailureLines: [String] {
        let expected = bundle?.all.filter { $0.result == XcresultTestCase.expectedFailureResult } ?? []
        guard !expected.isEmpty else {
            return []
        }
        let heading = "**Expected failures (\(expected.count))** — an `XCTExpectFailure` / `withKnownIssue` issue, not a failure"
        return [heading, ""]
            + expected.map { test in
                let reason = test.expectedFailureReasons.first.map { " — \(TestRunSummary.cell($0))" } ?? ""
                return "- \(TestRunSummary.cell(test.displayName))\(reason)"
            }
            + [""]
    }

    public init(bundle: XcresultTestCases?, report: XcsiftTestReport?, repositoryRoot: String) {
        self.bundle = bundle
        self.report = report
        self.repositoryRoot = repositoryRoot
    }

    /// One decimal; a sub-0.1 s test reads `< 0.1 s` rather than `0.0 s`; no duration reads empty.
    static func durationText(_ seconds: TimeInterval?) -> String {
        guard let seconds else {
            return ""
        }
        return seconds < 0.1 ? "< 0.1 s" : "\(TestLaneTiming.secondsText(seconds)) s"
    }

    /// A bundle row: the first failure message, with how many more the test had, and its location.
    func bundleRow(_ test: XcresultTestCase) -> String {
        let first = test.failureMessages.first
        let more = test.failureMessages.count - 1
        let message = (first?.message ?? "") + (more > 0 ? " (+\(more) more)" : "")
        let place = location(file: first?.file, line: first?.line)
        return row([test.displayName, message, place, Self.durationText(test.duration)])
    }

    /// A fallback row, from xcsift's `failed_tests` entry.
    func logRow(_ test: XcsiftTestReport.FailedTest) -> String {
        let place = location(file: test.file, line: test.line)
        return row([test.test, test.message ?? "", place, Self.durationText(test.duration)])
    }

    func row(_ cells: [String]) -> String {
        "| " + cells.map(TestRunSummary.cell).joined(separator: " | ") + " |"
    }

    func location(file: String?, line: Int?) -> String {
        TestRunSummary.location(file: file, line: line, repositoryRoot: repositoryRoot)
    }
}
