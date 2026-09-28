//
//  TestRunRecord+Markdown.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `build/TestSummary-<label>.md`, rendered from the run's record — the ONE renderer of the run summary.
//  ``TestRunSummary/markdown``, ``TestRunResults`` and ``TestRunBuildErrors`` all render through the
//  section functions here, so the summary a run writes is a view of the record it writes beside it.
//
//  Every file path in the record is already repository-relative, so a location renders as
//  `Projects/…:42` with no root to strip. Pure; rendering never fails.
//

import Foundation

extension TestRunRecord {
    /// The whole document, ending in a newline so appended sections stay separate.
    public var markdown: String {
        let timing = timing
        var lines = ["### \(status.heading) — \(timing.laneName) · \(timing.platform)", ""]
        lines += [
            "Scheme `\(scheme)` — \(Self.countsText(counts, source: resultsSource))",
            "",
            "Timing: \(timing.figures)",
            ""
        ]
        lines += Self.buildErrorLines(buildErrors, source: resultsSource)
        lines += Self.failedTestLines(failures, source: resultsSource)
        lines += Self.expectedFailureLines(expectedFailures)
        lines += flakyTestLines
        lines += nearAllowanceLines
        lines += slowTestLines
        lines += [
            "_The index, not the evidence: triage from `\(xcresultPath)` and `\(rawLogPath)`._",
            ""
        ]
        return lines.joined(separator: "\n")
    }

    /// The flaky list as reconciled with the `.xcresult`: the confirmed and the unconfirmed names listed,
    /// the names the bundle contradicts stated once as not flaky.
    var flakyTestLines: [String] {
        var lines: [String] = []
        let reported = flaky.confirmed.count + flaky.unconfirmed.count
        if reported > 0 {
            let note = FlakyTestReconciliation.unconfirmedNote(bundleRead: flaky.checkedAgainstBundle)
            lines += ["**Flaky tests (\(reported))** — failed, then passed on a retry", ""]
                + flaky.confirmed.map { "- \(TestRunSummary.cell($0))" }
                + flaky.unconfirmed.map { "- \(TestRunSummary.cell($0)) (\(note))" }
                + [""]
        }
        if !flaky.notFlaky.isEmpty {
            lines += [
                "Not flaky, though xcsift listed \(flaky.notFlaky.count == 1 ? "it" : "them") — the `.xcresult` records "
                    + "no failed attempt beside a passing one (an `XCTExpectFailure` expected failure reads as a failure "
                    + "to xcsift): " + flaky.notFlaky.map { "`\($0)`" }.joined(separator: ", "),
                ""
            ]
        }
        return lines
    }

    var nearAllowanceLines: [String] {
        guard nearAllowanceChecked else {
            return []
        }
        let listed = nearAllowance
        let check = NearAllowanceCheck(defaultAllowance: defaultAllowanceSeconds)
        guard !listed.isEmpty else {
            return [
                "Near the per-test allowance: none (no passing test over \(check.thresholdSummary)) — "
                    + "\(TestRunSummary.xcsiftSourceNote).",
                ""
            ]
        }
        return [
            "**Near the per-test allowance (\(listed.count))** — passing tests over \(check.thresholdSummary), "
                + TestRunSummary.xcsiftSourceNote,
            ""
        ]
            + listed.map { test in
                let share = check.shareText(XcsiftTestReport.TimedTest(test: test.name, duration: test.seconds))
                return "- \(TestRunSummary.cell(test.name)) — \(share)"
            }
            + [""]
    }

    var slowTestLines: [String] {
        guard !slowTests.isEmpty else {
            return []
        }
        let threshold = TestLaneTiming.secondsText(slowThresholdSeconds)
        let heading = slowTestCount > slowTests.count
            ? "**Slow tests** — the \(slowTests.count) slowest of \(slowTestCount) over \(threshold) s, "
            + TestRunSummary.xcsiftSourceNote
            : "**Slow tests (\(slowTestCount))** — over \(threshold) s, \(TestRunSummary.xcsiftSourceNote)"
        return [heading, "", "| Test | Duration |", "|---|---|"]
            + slowTests.map { "| \(TestRunSummary.cell($0.name)) | \(TestLaneTiming.secondsText($0.seconds)) s |" }
            + [""]
    }

    /// `**11 passed · 0 failed** · 0 skipped · 1 expected failure`, or the marked xcsift fallback.
    static func countsText(_ counts: Counts?, source: ResultsSource) -> String {
        switch (source, counts) {
        case let (.bundle, counts?):
            let expectedCount = counts.expectedFailures ?? 0
            let expected = expectedCount == 1 ? "1 expected failure" : "\(expectedCount) expected failures"
            let otherCount = counts.other ?? 0
            let other = otherCount > 0 ? " · \(otherCount) with another result" : ""
            return "**\(counts.passed) passed · \(counts.failed) failed** · \(counts.skipped ?? 0) skipped · "
                + expected + other
        case let (.log, counts?):
            return "**\(counts.passed) passed · \(counts.failed) failed** \(TestRunResults.logFallbackNote)"
        default:
            return "**no test results** — the `.xcresult` was unreadable and the raw log gave no xcsift summary"
        }
    }

    /// The Failed-tests table — empty when nothing failed; marked when the list is the log's.
    static func failedTestLines(_ failures: [Failure], source: ResultsSource) -> [String] {
        guard !failures.isEmpty else {
            return []
        }
        let heading = source == .bundle
            ? "**Failed tests (\(failures.count))**"
            : "**Failed tests (\(failures.count))** \(TestRunResults.logFallbackNote)"
        let header = ["| Test | Message | Location | Duration |", "|---|---|---|---|"]
        return [heading, ""] + header + failures.map(failureRow) + [""]
    }

    /// The tests whose only issues were expected — never failures.
    static func expectedFailureLines(_ expected: [ExpectedFailure]) -> [String] {
        guard !expected.isEmpty else {
            return []
        }
        let heading = "**Expected failures (\(expected.count))** — an `XCTExpectFailure` / `withKnownIssue` issue, not a failure"
        return [heading, ""]
            + expected.map { test in
                let reason = test.reason.map { " — \(TestRunSummary.cell($0))" } ?? ""
                return "- \(TestRunSummary.cell(test.test))\(reason)"
            }
            + [""]
    }

    /// The Build errors section — empty when there is nothing to list. Marked by whether the bundle
    /// confirmed the build failed or could not be read at all.
    static func buildErrorLines(_ errors: [BuildError], source: ResultsSource) -> [String] {
        guard !errors.isEmpty else {
            return []
        }
        let shown = errors.prefix(TestRunSummary.buildErrorLimit)
        let rest = errors.count - shown.count
        let note = source == .bundle ? TestRunBuildErrors.noTestsNote : TestRunBuildErrors.unreadableBundleNote
        let heading = "**Build errors (\(errors.count))** — \(TestRunSummary.xcsiftSourceNote); \(note)"
        return [heading, "", "| Message | Location |", "|---|---|"]
            + shown.map { error in
                let place = TestRunSummary.location(file: error.file, line: error.line, repositoryRoot: "")
                return "| \(TestRunSummary.cell(error.message)) | \(TestRunSummary.cell(place)) |"
            }
            + (rest > 0 ? ["", "+\(rest) more — the full list is in the raw log"] : [])
            + [""]
    }

    /// One Failed-table row: the first message with how many more the test had, its location, its duration.
    static func failureRow(_ failure: Failure) -> String {
        let message = failure.message + (failure.moreMessages > 0 ? " (+\(failure.moreMessages) more)" : "")
        let place = TestRunSummary.location(file: failure.file, line: failure.line, repositoryRoot: "")
        let cells = [failure.test, message, place, TestRunResults.durationText(failure.seconds)]
        return "| " + cells.map(TestRunSummary.cell).joined(separator: " | ") + " |"
    }
}
