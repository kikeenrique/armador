//
//  TestRunResults.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run summary's test results (TC-106): the counts line, the Failed-tests table and the
//  Expected-failures list, rendered from the lane's `.xcresult` (``XcresultTestCases``, the one bounded
//  read `armador test` already makes for the flaky reconciliation).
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
//  This type decides WHAT the figures are; the run's record carries them and renders them
//  (``TestRunRecord``), so the text below is the record's rendering and exists in one place only.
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

    /// Which source the figures below come from.
    public var source: TestRunRecord.ResultsSource {
        if bundle != nil {
            return .bundle
        }
        return report == nil ? .none : .log
    }

    /// The counts by each test's final result, or xcsift's passed and failed; `nil` with neither.
    public var counts: TestRunRecord.Counts? {
        if let bundle {
            let counts = XcresultTestCounts(bundle)
            return TestRunRecord.Counts(passed: counts.passed,
                                        failed: counts.failed,
                                        skipped: counts.skipped,
                                        expectedFailures: counts.expectedFailures,
                                        other: counts.other)
        }
        return report.map {
            TestRunRecord.Counts(passed: $0.passedCount, failed: $0.failedCount, skipped: nil, expectedFailures: nil, other: nil)
        }
    }

    /// Every `Failed` test with its first failure message (and how many more it had), or xcsift's
    /// `failed_tests` when the bundle is unreadable. Locations are repository-relative.
    public var failures: [TestRunRecord.Failure] {
        if let bundle {
            return bundle.all.filter { $0.result == XcresultTestCase.failedResult }.map(bundleFailure)
        }
        return report?.failedTests.map(logFailure) ?? []
    }

    /// The tests whose only issues were expected. Empty without a bundle: xcsift cannot tell an expected
    /// failure from a failure (TC-104).
    public var expectedFailures: [TestRunRecord.ExpectedFailure] {
        let expected = bundle?.all.filter { $0.result == XcresultTestCase.expectedFailureResult } ?? []
        return expected.map { TestRunRecord.ExpectedFailure(test: $0.displayName, reason: $0.expectedFailureReasons.first) }
    }

    /// `**11 passed · 0 failed** · 0 skipped · 1 expected failure`, or the marked xcsift fallback —
    /// rendered by the record's renderer (``TestRunRecord/markdown``).
    public var countsText: String {
        TestRunRecord.countsText(counts, source: source)
    }

    /// The Failed-tests table — empty when nothing failed.
    public var failedTestLines: [String] {
        TestRunRecord.failedTestLines(failures, source: source)
    }

    /// The Expected-failures list — empty when there is none.
    public var expectedFailureLines: [String] {
        TestRunRecord.expectedFailureLines(expectedFailures)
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

    /// A bundle failure: the first failure message, how many more the test had, and its location.
    func bundleFailure(_ test: XcresultTestCase) -> TestRunRecord.Failure {
        let first = test.failureMessages.first
        return TestRunRecord.Failure(test: test.displayName,
                                     message: first?.message ?? "",
                                     moreMessages: max(0, test.failureMessages.count - 1),
                                     file: relative(first?.file),
                                     line: first?.line,
                                     seconds: test.duration,
                                     attempts: test.attemptResults.count > 1 ? test.attemptResults.count : nil)
    }

    /// A fallback failure, from xcsift's `failed_tests` entry.
    func logFailure(_ test: XcsiftTestReport.FailedTest) -> TestRunRecord.Failure {
        TestRunRecord.Failure(test: test.test,
                              message: test.message ?? "",
                              moreMessages: 0,
                              file: relative(test.file),
                              line: test.line,
                              seconds: test.duration,
                              attempts: nil)
    }

    func relative(_ file: String?) -> String? {
        TestRunSummary.relativePath(file, repositoryRoot: repositoryRoot)
    }
}
