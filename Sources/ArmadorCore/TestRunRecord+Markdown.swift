//
//  TestRunRecord+Markdown.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The one renderer of the run summary, `build/TestSummary-<label>.md`: ``TestRunSummary``,
/// ``TestRunResults`` and ``TestRunBuildErrors`` all render through these section functions, so the
/// summary is a view of the record written beside it.
extension TestRunRecord {
    /// The counts line of a build-for-testing run, which executes no test.
    public static let buildOnlyText = "**build for testing** — test products only, no test run"

    /// The Build errors heading's note on a build-for-testing run, which fails on a compiler warning
    /// too (`TestInvocation.xcsiftArguments`), so a listed entry may be one.
    public static let buildOnlyWarningsNote = "a build-for-testing run fails on any warning, so a warning is listed here too"

    /// The whole document, ending in a newline so appended sections stay separate.
    public var markdown: String {
        let timing = timing
        var lines = ["### \(status.heading) — \(timing.laneName) · \(timing.platform)", ""]
        lines += [
            "Scheme `\(scheme)` — "
                + (isBuildOnly ? Self.buildOnlyText : Self.countsText(counts, source: resultsSource)),
            "",
            "Timing: \(timing.figures)",
            ""
        ]
        lines += Self.buildErrorLines(buildErrors, source: resultsSource, buildOnly: isBuildOnly)
        lines += letThroughWarningLines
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

    /// The warnings the run let through, so a green build still shows them; empty when there were none.
    var letThroughWarningLines: [String] {
        guard let letThroughWarnings, !letThroughWarnings.isEmpty else {
            return []
        }
        return ["**Warnings let through (\(letThroughWarnings.count))** — \(AssetCatalogTraitSetWarning.reason)", ""]
            + letThroughWarnings.map { "- \(TestRunSummary.cell($0))" }
            + [""]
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
        case (.bundle, nil),
             (.log, nil),
             (ResultsSource.none, _):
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
        let shown = Array(failures.prefix(TestRunSummary.failedTestLimit))
        let rest = failures.count - shown.count
        let whole = source == .bundle ? "the `.xcresult`" : "the raw log"
        return [heading, ""] + header + shown.map(failureRow)
            + TestRunSummary.cutNoteLines(shown.flatMap(failureCells), wholeIn: whole)
            + (rest > 0 ? ["", "+\(rest) more — the full list is in \(whole)"] : [])
            + [""]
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
    /// confirmed the build failed or could not be read at all, and, on a build-for-testing run, by
    /// ``buildOnlyWarningsNote``.
    static func buildErrorLines(_ errors: [BuildError], source: ResultsSource, buildOnly: Bool = false) -> [String] {
        guard !errors.isEmpty else {
            return []
        }
        let shown = errors.prefix(TestRunSummary.buildErrorLimit)
        let rest = errors.count - shown.count
        let note = source == .bundle ? TestRunBuildErrors.noTestsNote : TestRunBuildErrors.unreadableBundleNote
        let warnings = buildOnly ? "; \(buildOnlyWarningsNote)" : ""
        let heading = "**Build errors (\(errors.count))** — \(TestRunSummary.xcsiftSourceNote); \(note)\(warnings)"
        return [heading, "", "| Message | Location |", "|---|---|"]
            + shown.map { error in
                let place = TestRunSummary.location(file: error.file, line: error.line, repositoryRoot: "")
                return "| \(TestRunSummary.cell(error.message)) | \(TestRunSummary.cell(place)) |"
            }
            + TestRunSummary.cutNoteLines(shown.map(\.message), wholeIn: "the raw log")
            + (rest > 0 ? ["", "+\(rest) more — the full list is in the raw log"] : [])
            + [""]
    }

    /// One Failed-table row: the first message with how many more the test had, its location, its duration.
    static func failureRow(_ failure: Failure) -> String {
        "| " + failureCells(failure).map(TestRunSummary.cell).joined(separator: " | ") + " |"
    }

    /// A Failed-table row's cells before ``TestRunSummary/cell(_:)``: test, message, location, duration.
    static func failureCells(_ failure: Failure) -> [String] {
        let message = failure.message + (failure.moreMessages > 0 ? " (+\(failure.moreMessages) more)" : "")
        let place = TestRunSummary.location(file: failure.file, line: failure.line, repositoryRoot: "")
        return [failure.test, message, place, TestRunResults.durationText(failure.seconds)]
    }
}
