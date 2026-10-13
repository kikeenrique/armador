//
//  TestReport+RunSection.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One run's `<details>` section in the test report: open when the run is not plainly green (it failed,
//  had a flaky test, or its pass was ruled inconclusive), closed otherwise. Inside: the counts, the task's
//  pass verdict, the failures, build errors, flaky tests, expected failures, the slowest tests and the
//  near-allowance list — each omitted when empty, and the last two dropped at a lower
//  ``TestReportDetail``. Every list is a bulleted list, not a table, so it reads on a phone. Pure.
//

import Foundation

extension TestReport {
    static func runSectionLines(_ record: TestRunRecord, note: TestSessionPass?, detail: TestReportDetail) -> [String] {
        let verdict = TestReportVerdict.run(record, note: note)
        var lines = [
            verdict == .passed ? "<details>" : "<details open>",
            "<summary>\(verdict.emoji) \(prose(runName(record))) · \(prose(record.platform)) · \(clock(record.wallSeconds))</summary>",
            "",
            summaryLine(record)
        ]
        if let note {
            lines.append("Pass verdict: \(TestReportVerdict.pass(note).emoji) \(note.verdict.rawValue) — \(prose(note.reason))")
        }
        lines.append("")
        lines += failureLines(record, detail: detail)
        lines += buildErrorLines(record, detail: detail)
        lines += flakyLines(record)
        lines += expectedFailureLines(record)
        if detail.showsSlowest {
            lines += slowestLines(record)
        }
        if detail.showsNearAllowance {
            lines += nearAllowanceLines(record)
        }
        lines += ["Evidence: \(code(record.xcresultPath)) · \(code(record.rawLogPath))", "", "</details>", ""]
        return lines
    }

    /// `Scheme `ExampleApp-Tests` · plan `Logic` · 12 passed · 1 failed · 0 skipped · 0 expected failures`,
    /// with the source named when the figures are not the bundle's.
    static func summaryLine(_ record: TestRunRecord) -> String {
        var parts = ["Scheme \(code(record.scheme))"]
        if let plan = record.testPlan {
            parts.append("plan \(code(plan))")
        }
        switch (record.resultsSource, record.counts) {
        case let (.bundle, counts?):
            parts.append("\(counts.passed) passed · \(counts.failed) failed · \(counts.skipped ?? 0) skipped · "
                + plural(counts.expectedFailures ?? 0, "expected failure"))
        case let (.log, counts?):
            parts.append("\(counts.passed) passed · \(counts.failed) failed \(TestRunResults.logFallbackNote)")
        default:
            parts.append("no test results — the `.xcresult` was unreadable and the raw log gave no xcsift summary")
        }
        return parts.joined(separator: " · ")
    }

    /// `- `Target.Suite test` — message (+1 more) · `file:line` · 2 attempts`, at most the detail's
    /// limit, then how many more and where they are.
    static func failureLines(_ record: TestRunRecord, detail: TestReportDetail) -> [String] {
        guard !record.failures.isEmpty else {
            return []
        }
        let source = record.resultsSource == .bundle ? "" : " \(TestRunResults.logFallbackNote)"
        let items = record.failures.prefix(detail.failureLimit).map { failure in
            var parts = ["- \(code(failure.test)) — \(prose(failure.message, limit: detail.messageLimit))"
                + (failure.moreMessages > 0 ? " (+\(failure.moreMessages) more)" : "")]
            if let place = location(file: failure.file, line: failure.line) {
                parts.append(code(place))
            }
            if let attempts = failure.attempts {
                parts.append("\(attempts) attempts")
            }
            return parts.joined(separator: " · ")
        }
        return ["**Failed (\(record.failures.count))**\(source)", ""]
            + items
            + moreLine(total: record.failures.count, shown: items.count, record: record)
            + [""]
    }

    /// The errors of a build that did not compile, capped like the failures.
    static func buildErrorLines(_ record: TestRunRecord, detail: TestReportDetail) -> [String] {
        guard !record.buildErrors.isEmpty else {
            return []
        }
        let items = record.buildErrors.prefix(detail.failureLimit).map { error in
            let place = location(file: error.file, line: error.line).map { " · \(code($0))" } ?? ""
            return "- \(prose(error.message, limit: detail.messageLimit))\(place)"
        }
        return ["**Build errors (\(record.buildErrors.count))**", ""]
            + items
            + moreLine(total: record.buildErrors.count, shown: items.count, record: record)
            + [""]
    }

    /// `… 12 more — see `build/xcodebuild-<label>.log``, or nothing when every item is shown.
    static func moreLine(total: Int, shown: Int, record: TestRunRecord) -> [String] {
        total > shown ? ["", "… \(total - shown) more — see \(code(record.rawLogPath))"] : []
    }

    /// The flaky tests: the bundle-confirmed ones, then xcsift's unconfirmed ones marked.
    static func flakyLines(_ record: TestRunRecord) -> [String] {
        guard flakyCount(record) > 0 else {
            return []
        }
        let note = FlakyTestReconciliation.unconfirmedNote(bundleRead: record.flaky.checkedAgainstBundle)
        return ["**Flaky (\(flakyCount(record)))** — failed, then passed on a retry", ""]
            + record.flaky.confirmed.map { "- \(code($0))" }
            + record.flaky.unconfirmed.map { "- \(code($0)) (\(note))" }
            + [""]
    }

    static func expectedFailureLines(_ record: TestRunRecord) -> [String] {
        guard !record.expectedFailures.isEmpty else {
            return []
        }
        return ["**Expected failures (\(record.expectedFailures.count))**", ""]
            + record.expectedFailures.map { test in
                "- \(code(test.test))" + (test.reason.map { " — \(prose($0))" } ?? "")
            }
            + [""]
    }

    /// The run's slowest tests, at most ``TestRunRecord/slowestLimit``.
    static func slowestLines(_ record: TestRunRecord) -> [String] {
        guard !record.slowest.isEmpty else {
            return []
        }
        return ["**Slowest**", ""]
            + record.slowest.prefix(TestRunRecord.slowestLimit).map { "- \(code($0.name)) — \(testSeconds($0.seconds))" }
            + [""]
    }

    /// The passing tests near the per-test allowance; omitted when there are none or it was not checked.
    static func nearAllowanceLines(_ record: TestRunRecord) -> [String] {
        guard record.nearAllowanceChecked, !record.nearAllowance.isEmpty else {
            return []
        }
        let check = NearAllowanceCheck(defaultAllowance: record.defaultAllowanceSeconds)
        return ["**Near the per-test allowance (\(record.nearAllowance.count))** — over \(check.thresholdSummary)", ""]
            + record.nearAllowance.map { test in
                "- \(code(test.name)) — \(check.shareText(XcsiftTestReport.TimedTest(test: test.name, duration: test.seconds)))"
            }
            + [""]
    }
}
