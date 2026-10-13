//
//  TestReport.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `build/TestReport.md` — one Markdown report over the run records of a test session
//  (`build/TestRun-<label>.json`, ``TestRunRecord``) and the pass verdicts its task noted
//  (``TestSessionPass``). `armador test-report` writes it; it is shaped to read as a GitHub PR comment and
//  on a phone:
//
//  - a title (`## Test results — <short sha or local> · <branch>`), then one verdict line: ✅ / ❌ / ⚠️
//    (⚠️ = green, but a flaky test or an inconclusive pass), the session's wall time — FIRST START TO LAST
//    END, not the sum of the runs' walls — and when it finished (UTC);
//  - an overview table, one row per run: verdict, platform, tests (passed · failed · skipped · expected
//    failures), flaky count, test time, wall;
//  - a Passes table when the task noted any verdicts;
//  - one `<details>` per run, OPEN when the run failed, had a flaky test or an inconclusive pass, closed
//    when green: failures (test, message, `file:line`, attempts), build errors, flaky tests, expected
//    failures, the slowest tests, the near-allowance list — an empty section is omitted.
//
//  Run times read `m:ss` (`h:mm:ss` from an hour); a single test's duration reads in seconds, one decimal,
//  because most tests take well under one. The report stays under ``commentLimit``: each failure list is
//  capped at ``failureLimit`` with a line naming how many more there are and the raw log that holds them,
//  and while the report is still over, sections are dropped in ``TestReportDetail``'s order.
//
//  Pure: records, passes and the clock are injected; rendering never fails. The report states facts only:
//  no ticket ids, no hidden markers.
//

import Foundation

public enum TestReport {
    /// GitHub's limit on one comment body, in characters.
    public static let commentLimit = 65536

    /// At most this many failures (and build errors) listed per run at full detail.
    public static let failureLimit = 20

    /// The report.
    ///
    /// - Parameters:
    ///   - records: the runs to report on, in any order — rendered by start time, then label.
    ///   - passes: the verdicts the task noted, matched to a run by label.
    ///   - now: when the report is rendered, stated in its last line.
    ///   - localBranch: the branch named in the title when no record carries a CI run.
    ///   - limit: the size the report must stay under, in UTF-16 code units (JavaScript's `length`,
    ///     which is at least the character count).
    public static func markdown(records: [TestRunRecord],
                                passes: [TestSessionPass],
                                now: Date,
                                localBranch: String? = nil,
                                limit: Int = commentLimit) -> String {
        let ordered = records.sorted { lhs, rhs in
            lhs.startedAt == rhs.startedAt ? lhs.label < rhs.label : lhs.startedAt < rhs.startedAt
        }
        var text = ""
        for detail in TestReportDetail.allCases {
            text = render(records: ordered, passes: passes, now: now, localBranch: localBranch, detail: detail)
            if text.utf16.count <= limit {
                return text
            }
        }
        return text
    }

    /// The report at one level of detail.
    static func render(records: [TestRunRecord],
                       passes: [TestSessionPass],
                       now: Date,
                       localBranch: String?,
                       detail: TestReportDetail) -> String {
        var lines = headerLines(records: records, passes: passes, localBranch: localBranch)
        lines += overviewLines(records: records, passes: passes)
        lines += passLines(passes)
        if detail.showsRunSections {
            for record in records {
                lines += runSectionLines(record, note: note(for: record, in: passes), detail: detail)
            }
        } else {
            lines += [
                "_The per-run sections are left out to keep this report under GitHub's comment limit; "
                    + "each run's `build/TestSummary-<label>.md` has them._",
                ""
            ]
        }
        lines += [
            "_Rendered \(utc(now, seconds: true)) from \(plural(records.count, "run record")). "
                + "The evidence is each run's `.xcresult` and raw log._",
            ""
        ]
        return lines.joined(separator: "\n")
    }

    /// The last pass verdict noted for the record's label, if any.
    static func note(for record: TestRunRecord, in passes: [TestSessionPass]) -> TestSessionPass? {
        passes.last { $0.label == record.label }
    }

    /// The run's flaky tests as the summary reports them: confirmed plus unconfirmed.
    static func flakyCount(_ record: TestRunRecord) -> Int {
        record.flaky.confirmed.count + record.flaky.unconfirmed.count
    }
}
