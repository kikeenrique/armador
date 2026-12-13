//
//  CIComment+JobSection.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CIComment {
    /// The job's section at `detail`, a level the comment's size budget can lower: the heading, the
    /// status line, then the job's runs as the session report renders them. The verdict is the worst
    /// of its runs', ❌ when the workflow says the job failed outside them, ⚠️ when it recorded no run.
    public static func jobSection(job: CICommentJob,
                                  records: [TestRunRecord],
                                  detail: TestReportDetail) -> CICommentSection {
        let ordered = records.sorted { lhs, rhs in
            lhs.startedAt == rhs.startedAt ? lhs.label < rhs.label : lhs.startedAt < rhs.startedAt
        }
        var lines = [job.key.heading, status(job: job, records: ordered).line, ""]
        if job.failedOutsideTests, !ordered.contains(where: { $0.status == .failed }) {
            lines += ["_The job failed outside its test runs — the job log names the step._", ""]
        }
        if ordered.isEmpty {
            lines += ["_No test run recorded in this job: it stopped before a test ran, or the run wrote no record._", ""]
        }
        if detail.showsRunSections {
            for record in ordered {
                lines += TestReport.runSectionLines(record, detail: detail)
            }
        } else if !ordered.isEmpty {
            lines += [CICommentSection.condensedNote, ""]
        }
        while lines.last?.isEmpty == true {
            lines.removeLast()
        }
        return CICommentSection(key: job.key, text: lines.joined(separator: "\n"))
    }

    /// The job's status line figures.
    public static func status(job: CICommentJob, records: [TestRunRecord]) -> CICommentStatus {
        var verdict = TestReportVerdict.combined(records.map(TestReportVerdict.run))
        if records.isEmpty {
            verdict = max(verdict, .warning)
        }
        if job.failedOutsideTests {
            verdict = .failed
        }
        return CICommentStatus(verdict: verdict,
                               attempt: job.attempt,
                               tests: testsCell(records),
                               flaky: records.map(TestReport.flakyCount).reduce(0, +),
                               wall: TestReport.clock(TestReport.sessionWall(records).seconds),
                               logURL: job.logURL)
    }

    /// The job's tests summed over its runs, as the session report's Tests cell reads: `118 · 1 · 0 · 0`;
    /// a figure one run's source does not know reads `–`; `no results` when no run has counts.
    static func testsCell(_ records: [TestRunRecord]) -> String {
        let counts = records.compactMap(\.counts)
        guard !counts.isEmpty else {
            return "no results"
        }
        let optionalSum = { (values: [Int?]) in
            values.contains(nil) ? "–" : String(values.compactMap(\.self).reduce(0, +))
        }
        let other = counts.compactMap(\.other).reduce(0, +)
        return [
            String(counts.map(\.passed).reduce(0, +)),
            String(counts.map(\.failed).reduce(0, +)),
            optionalSum(counts.map(\.skipped)),
            optionalSum(counts.map(\.expectedFailures))
        ].joined(separator: " · ") + (other > 0 ? " · \(other) other" : "")
    }
}
