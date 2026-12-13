//
//  CIComment+Overview.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension CIComment {
    /// `❌ **1 of 2 jobs failed** · 1 flaky test · updated <yyyy-mm-dd hh:mm> UTC`, regenerated from the
    /// sections' status lines so it always agrees with them. A section whose status does not read
    /// (edited by hand) counts as a warning.
    static func verdictLine(_ sections: [CICommentSection], now: Date) -> String {
        let statuses = sections.map(\.status)
        let verdicts = statuses.map { $0?.verdict ?? .warning }
        let failed = verdicts.filter { $0 == .failed }.count
        let headline = switch (sections.count, failed) {
        case (1, 0):
            "the job passed"
        case (1, _):
            "the job failed"
        case (_, 0):
            "all \(sections.count) jobs passed"
        default:
            "\(failed) of \(sections.count) jobs failed"
        }
        var parts = ["\(TestReportVerdict.combined(verdicts).emoji) **\(headline)**"]
        let flaky = statuses.compactMap { $0?.flaky }.reduce(0, +)
        if flaky > 0 {
            parts.append(TestReport.plural(flaky, "flaky test"))
        }
        parts.append("updated \(TestReport.utc(now))")
        return parts.joined(separator: " · ")
    }

    /// `| | Job | Attempt | Tests | Flaky | Test runs | Log |`, one row per section, then the legend. The
    /// `Test runs` cell is the section status's wall time of the job's `armador test` runs — never the job's
    /// whole duration, which also holds checkout, install, generate and builds; the legend says so.
    static func overviewLines(_ sections: [CICommentSection]) -> [String] {
        let header = ["| | Job | Attempt | Tests | Flaky | Test runs | Log |", "|---|---|---|---|---|---|---|"]
        let rows = sections.map { section in
            // Only the pipe is escaped: the table sits outside any `<details>`, so `&` reads as itself.
            let name = section.key.name.replacingOccurrences(of: "|", with: "\\|")
            guard let status = section.status else {
                return "| ? | \(name) | – | – | – | – | – |"
            }
            let cells = [
                status.verdict.emoji,
                name,
                String(status.attempt),
                status.tests,
                String(status.flaky),
                status.wall,
                status.logURL.map { "[log](\($0))" } ?? "–"
            ]
            return "| " + cells.joined(separator: " | ") + " |"
        }
        return header + rows + [
            "",
            "_Tests: passed · failed · skipped · expected failures. A job is added here when it finishes; "
                + "a re-run replaces its section. Test runs: the wall time of the job's test runs, "
                + "not the job's duration._",
            ""
        ]
    }
}
