//
//  TestReport+Header.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The test report's first two lines: the title — the commit and branch from the records' GitHub run,
//  or `local` and the checkout's branch — and the overall verdict with the session's wall time and when
//  it finished. Pure.
//

import Foundation

extension TestReport {
    static func headerLines(records: [TestRunRecord], passes: [TestSessionPass], localBranch: String?) -> [String] {
        [title(records: records, localBranch: localBranch), "", verdictLine(records: records, passes: passes), ""]
    }

    /// `## Test results — 1a2b3c4 · feature/x`, `## Test results — local · feature/x`, or
    /// `## Test results — local` with no branch known.
    static func title(records: [TestRunRecord], localBranch: String?) -> String {
        let ci = records.lazy.compactMap(\.ci).first
        let sha = ci?.sha.map { String($0.prefix(7)) } ?? "local"
        let branch = ci.map { $0.headRef ?? $0.refName } ?? localBranch
        let parts = [sha] + (branch.map { [$0] } ?? [])
        return "## Test results — " + parts.joined(separator: " · ")
    }

    /// The overall verdict — the worst of every run's and every noted pass's — then what makes it so, the
    /// wall time and the finish: `❌ **1 of 3 runs failed** · 1 flaky test · wall 4:12 (first start to
    /// last end) · finished 2026-09-28 12:34 UTC`.
    static func verdictLine(records: [TestRunRecord], passes: [TestSessionPass]) -> String {
        let runVerdicts = records.map { TestReportVerdict.run($0, note: note(for: $0, in: passes)) }
        let verdict = TestReportVerdict.combined(runVerdicts + passes.map(TestReportVerdict.pass))
        let failedRuns = runVerdicts.filter { $0 == .failed }.count
        let headline = switch (records.count, failedRuns) {
        case (1, 0):
            "the run passed"
        case (1, _):
            "the run failed"
        case (_, 0):
            "all \(records.count) runs passed"
        default:
            "\(failedRuns) of \(records.count) runs failed"
        }
        var parts = ["\(verdict.emoji) **\(headline)**"]
        let flaky = records.map(flakyCount).reduce(0, +)
        if flaky > 0 {
            parts.append(plural(flaky, "flaky test"))
        }
        let inconclusive = passes.filter { $0.verdict == .inconclusive }.count
        if inconclusive > 0 {
            parts.append(plural(inconclusive, "inconclusive pass", "inconclusive passes"))
        }
        let labels = Set(records.map(\.label))
        let failedNotesAlone = passes.filter { $0.verdict == .failed && !labels.contains($0.label) }.count
        if failedNotesAlone > 0 {
            parts.append("\(plural(failedNotesAlone, "pass", "passes")) noted failed with no run record")
        }
        parts.append(wallText(records))
        if let last = records.map(\.endedAt).max() {
            parts.append("finished \(utc(last))")
        }
        return parts.joined(separator: " · ")
    }

    /// `wall 4:12 (first start to last end)` — or, when a record has no real start and end (a record
    /// written without a context), `wall 4:12 (sum of the runs)`.
    static func wallText(_ records: [TestRunRecord]) -> String {
        let wall = sessionWall(records)
        return "wall \(clock(wall.seconds)) " + (wall.spansRuns ? "(first start to last end)" : "(sum of the runs)")
    }

    /// The records' wall time: first start to last end (`spansRuns`), or — when a record has no real start
    /// and end — the sum of the runs' walls.
    static func sessionWall(_ records: [TestRunRecord]) -> (seconds: Double, spansRuns: Bool) {
        let dated = !records.isEmpty && records
            .allSatisfy { $0.startedAt.timeIntervalSince1970 > 0 && $0.endedAt >= $0.startedAt }
        if dated, let start = records.map(\.startedAt).min(), let end = records.map(\.endedAt).max() {
            return (end.timeIntervalSince(start), true)
        }
        return (records.map(\.wallSeconds).reduce(0, +), false)
    }
}
