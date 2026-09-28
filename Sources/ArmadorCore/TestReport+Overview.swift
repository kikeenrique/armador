//
//  TestReport+Overview.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The test report's two tables: the overview, one row per run, and the Passes table of the verdicts the
//  task noted (absent when it noted none). Pure.
//

import Foundation

extension TestReport {
    /// `| | Run | Platform | Tests | Flaky | Test time | Wall |`, one row per run, then the Tests legend.
    static func overviewLines(records: [TestRunRecord], passes: [TestSessionPass]) -> [String] {
        let header = ["| | Run | Platform | Tests | Flaky | Test time | Wall |", "|---|---|---|---|---|---|---|"]
        let rows = records.map { record in
            let verdict = TestReportVerdict.run(record, note: note(for: record, in: passes))
            let cells = [
                verdict.emoji,
                cell(runName(record)),
                cell(record.platform),
                testsCell(record),
                String(flakyCount(record)),
                record.testSeconds.map(clock) ?? "n/a",
                clock(record.wallSeconds)
            ]
            return "| " + cells.joined(separator: " | ") + " |"
        }
        return header + rows + ["", "_Tests: passed · failed · skipped · expected failures._", ""]
    }

    /// `12 · 1 · 0 · 2` from the bundle; `12 · 1 · – · –` from the log, which knows only passed and
    /// failed; `no results` with neither. A result the four do not cover adds `· N other`.
    static func testsCell(_ record: TestRunRecord) -> String {
        guard let counts = record.counts else {
            return "no results"
        }
        let optional = { (value: Int?) in value.map(String.init) ?? "–" }
        let other = (counts.other ?? 0) > 0 ? " · \(counts.other ?? 0) other" : ""
        return "\(counts.passed) · \(counts.failed) · \(optional(counts.skipped)) · \(optional(counts.expectedFailures))"
            + other
    }

    /// `| Pass | Verdict | Reason |` — the task's verdicts in the order noted; empty when there are none.
    static func passLines(_ passes: [TestSessionPass]) -> [String] {
        guard !passes.isEmpty else {
            return []
        }
        let rows = passes.map { pass in
            let verdict = "\(TestReportVerdict.pass(pass).emoji) \(pass.verdict.rawValue)"
            return "| \(cell(pass.label.isEmpty ? "(unlabelled)" : pass.label)) | \(verdict) | \(cell(pass.reason)) |"
        }
        return ["**Passes**", "", "| Pass | Verdict | Reason |", "|---|---|---|"] + rows + [""]
    }
}
