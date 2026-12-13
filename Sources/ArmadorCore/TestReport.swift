//
//  TestReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// `build/TestReport.md`: one Markdown report over a test session's run records (``TestRunRecord``),
/// shaped to read as a GitHub PR comment and on a phone.
///
/// The session's wall time runs from the first start to the last end, not the sum of the runs. While
/// the report is over ``commentLimit``, sections are dropped in ``TestReportDetail``'s order. Layout:
/// `specs/build-and-commands.md` § Test sessions and the session report.
public enum TestReport {
    /// GitHub's limit on one comment body, in characters.
    public static let commentLimit = 65536

    /// At most this many failures (and build errors) listed per run at full detail.
    public static let failureLimit = 20

    /// The report.
    ///
    /// - Parameters:
    ///   - records: the runs to report on, in any order — rendered by start time, then label.
    ///   - now: when the report is rendered, stated in its last line.
    ///   - localBranch: the branch named in the title when no record carries a CI run.
    ///   - limit: the size the report must stay under, in UTF-16 code units (JavaScript's `length`,
    ///     which is at least the character count).
    public static func markdown(records: [TestRunRecord],
                                now: Date,
                                localBranch: String? = nil,
                                limit: Int = commentLimit) -> String {
        let ordered = records.sorted { lhs, rhs in
            lhs.startedAt == rhs.startedAt ? lhs.label < rhs.label : lhs.startedAt < rhs.startedAt
        }
        var text = ""
        for detail in TestReportDetail.allCases {
            text = render(records: ordered, now: now, localBranch: localBranch, detail: detail)
            if text.utf16.count <= limit {
                return text
            }
        }
        return text
    }

    /// The report at one level of detail.
    static func render(records: [TestRunRecord],
                       now: Date,
                       localBranch: String?,
                       detail: TestReportDetail) -> String {
        var lines = headerLines(records: records, localBranch: localBranch)
        lines += overviewLines(records: records)
        if detail.showsRunSections {
            for record in records {
                lines += runSectionLines(record, detail: detail)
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

    /// The run's flaky tests as the summary reports them: confirmed plus unconfirmed.
    static func flakyCount(_ record: TestRunRecord) -> Int {
        record.flaky.confirmed.count + record.flaky.unconfirmed.count
    }
}
