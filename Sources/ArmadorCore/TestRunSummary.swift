//
//  TestRunSummary.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The short Markdown summary `armador test` writes after EVERY run that reaches its end — green or
//  red (TC-75): lane, platform, status, counts, the timing line, the build errors of a run that did not
//  compile (a red build otherwise reads `0 passed · 0 failed` with no reason), the failed tests with their message,
//  file:line and duration, the expected failures, the flaky tests (a retried-and-rescued test is a finding,
//  AGENTS.md § CI/CD) as checked against the `.xcresult`'s attempts (``FlakyTestReconciliation``, TC-104),
//  the TC-89 re-pressed segments (``RePressScan``), the slow tests and the near-allowance list.
//  ``TestRunSummaryDestinations`` says where it goes.
//
//  WHERE EACH FIGURE COMES FROM. The counts, the Failed table and the expected failures come from the
//  lane's `.xcresult` (``TestRunResults``, TC-106) — xcsift's reading of the raw log proved wrong in both
//  directions (TC-82, TC-104) — and fall back to xcsift, marked "(from the log — result bundle
//  unreadable)", only when the bundle could not be read. The build errors (a failed compile writes no
//  test results), the slow tests and the near-allowance list are xcsift's reading of the raw log and say
//  so; the timing line marks its own fallback. The bundle's figures are unmarked. Still the index, never
//  the evidence: the summary ends by naming the `.xcresult` and the raw log, and triage starts from
//  those. Its status is armador's own verdict (``TestLaneStatus``), never xcsift's `status` field.
//
//  Pure: every input is injected, and rendering never fails — a missing bundle and a missing xcsift
//  document render a summary that says so.
//

import Foundation

public struct TestRunSummary: Sendable, Equatable {
    /// At most this many slow tests are tabled — the iOS unit lane lists ~280 at the 1 s default, and
    /// the run page wants the head of that series, not all of it. The count of the rest is stated.
    public static let slowTestLimit = 20

    /// At most this many build errors are tabled — the first errors are the ones that explain the
    /// break, and a cascade after them is noise on a run page. The count of the rest is stated.
    public static let buildErrorLimit = 20

    /// How a section taken from xcsift's reading of the raw log is marked.
    static let xcsiftSourceNote = "from xcsift's reading of the raw log"

    public let timing: TestLaneTiming
    public let scheme: String
    public let status: TestLaneStatus
    /// The parsed xcsift document; `nil` when none could be read (an empty log, a killed pass).
    public let report: XcsiftTestReport?
    public let nearAllowance: NearAllowanceCheck
    /// The user's `--slow-threshold`; `0` means the slow listing is off.
    public let slowThreshold: TimeInterval
    /// The repository root, stripped from failure file paths so a location reads `Projects/…:42`.
    public let repositoryRoot: String
    /// xcsift's `flaky_tests` checked against the `.xcresult` (TC-104).
    public let flaky: FlakyTestReconciliation
    /// The TC-89 re-press scan of the `.xcresult`'s UI tests.
    public let rePressScan: RePressScan
    /// The counts, Failed table and expected failures — the bundle's, or xcsift's marked fallback.
    public let results: TestRunResults

    /// The slow tests over the user's threshold, slowest first — the internal pass may have listed more
    /// (it asks for the lower of this and the near-allowance threshold).
    public var slowTests: [XcsiftTestReport.TimedTest] {
        guard slowThreshold > 0, let report else {
            return []
        }
        return report.slowTests
            .filter { $0.duration > slowThreshold }
            .sorted { $0.duration > $1.duration }
    }

    /// The whole document, ending in a newline so appended sections stay separate.
    public var markdown: String {
        var lines = ["### \(status.heading) — \(timing.laneName) · \(timing.platform)", ""]
        lines += overviewLines
        lines += buildErrorLines
        lines += results.failedTestLines
        lines += results.expectedFailureLines
        lines += flakyTestLines
        lines += rePressScan.markdownLines
        lines += nearAllowanceLines
        lines += slowTestLines
        let bundle = TestInvocation.resultBundleURL(label: timing.label, buildDir: URL(fileURLWithPath: "build"))
        let log = TestInvocation.rawLogURL(label: timing.label, buildDir: URL(fileURLWithPath: "build"))
        lines += [
            "_The index, not the evidence: triage from `build/\(bundle.lastPathComponent)` and "
                + "`build/\(log.lastPathComponent)`._",
            ""
        ]
        return lines.joined(separator: "\n")
    }

    var overviewLines: [String] {
        [
            "Scheme `\(scheme)` — \(results.countsText)",
            "",
            "Timing: \(timing.figures)",
            ""
        ]
    }

    /// From the raw log whatever the bundle says: a failed compile writes no test results.
    var buildErrorLines: [String] {
        guard let errors = report?.buildErrors, !errors.isEmpty else {
            return []
        }
        let shown = errors.prefix(Self.buildErrorLimit)
        let rest = errors.count - shown.count
        let heading = "**Build errors (\(errors.count))** — \(Self.xcsiftSourceNote)"
        return [heading, "", "| Message | Location |", "|---|---|"]
            + shown.map { error in
                "| \(Self.cell(error.message ?? "")) | \(Self.cell(location(file: error.file, line: error.line))) |"
            }
            + (rest > 0 ? ["", "+\(rest) more — the full list is in the raw log"] : [])
            + [""]
    }

    /// xcsift's `flaky_tests` as reconciled with the `.xcresult` (TC-104): the confirmed and the
    /// unconfirmed names listed, the names the bundle contradicts stated once as not flaky.
    var flakyTestLines: [String] {
        var lines: [String] = []
        if flaky.reportedCount > 0 {
            let note = FlakyTestReconciliation.unconfirmedNote(bundleRead: flaky.bundleRead)
            lines += ["**Flaky tests (\(flaky.reportedCount))** — failed, then passed on a retry", ""]
                + flaky.confirmed.map { "- \(Self.cell($0))" }
                + flaky.unconfirmed.map { "- \(Self.cell($0)) (\(note))" }
                + [""]
        }
        if !flaky.dropped.isEmpty {
            lines += [
                "Not flaky, though xcsift listed \(flaky.dropped.count == 1 ? "it" : "them") — the `.xcresult` records no "
                    + "failed attempt beside a passing one (an `XCTExpectFailure` expected failure reads as a failure to "
                    + "xcsift, TC-104): " + flaky.dropped.map { "`\($0)`" }.joined(separator: ", "),
                ""
            ]
        }
        return lines
    }

    var nearAllowanceLines: [String] {
        guard nearAllowance.threshold != nil, let report else {
            return []
        }
        let listed = nearAllowance.tests(in: report)
        guard !listed.isEmpty else {
            return [
                "Near the per-test allowance: none (no passing test over \(nearAllowance.thresholdSummary)) — "
                    + "\(Self.xcsiftSourceNote).",
                ""
            ]
        }
        return [
            "**Near the per-test allowance (\(listed.count))** — passing tests over \(nearAllowance.thresholdSummary), "
                + Self.xcsiftSourceNote,
            ""
        ]
            + listed.map { "- \(Self.cell($0.test)) — \(nearAllowance.shareText($0))" }
            + [""]
    }

    var slowTestLines: [String] {
        let slow = slowTests
        guard !slow.isEmpty else {
            return []
        }
        let shown = slow.prefix(Self.slowTestLimit)
        let threshold = TestLaneTiming.secondsText(slowThreshold)
        let heading = slow.count > shown.count
            ? "**Slow tests** — the \(shown.count) slowest of \(slow.count) over \(threshold) s, " + Self.xcsiftSourceNote
            : "**Slow tests (\(slow.count))** — over \(threshold) s, \(Self.xcsiftSourceNote)"
        return [heading, "", "| Test | Duration |", "|---|---|"]
            + shown.map { "| \(Self.cell($0.test)) | \(TestLaneTiming.secondsText($0.duration)) s |" }
            + [""]
    }

    public init(timing: TestLaneTiming,
                scheme: String,
                status: TestLaneStatus,
                report: XcsiftTestReport?,
                nearAllowance: NearAllowanceCheck,
                slowThreshold: TimeInterval,
                repositoryRoot: String,
                flaky: FlakyTestReconciliation? = nil,
                rePressScan: RePressScan = .none,
                bundle: XcresultTestCases? = nil) {
        self.timing = timing
        self.scheme = scheme
        self.status = status
        self.report = report
        self.nearAllowance = nearAllowance
        self.slowThreshold = max(0, slowThreshold)
        self.repositoryRoot = repositoryRoot
        // No reconciliation given: xcsift's list, unconfirmed — exactly what an unreadable bundle gives.
        self.flaky = flaky ?? FlakyTestReconciliation(xcsiftFlakyTests: report?.flakyTests ?? [], bundle: nil)
        self.rePressScan = rePressScan
        // No bundle given: xcsift's counts and failed list, marked — exactly what an unreadable bundle gives.
        results = TestRunResults(bundle: bundle, report: report, repositoryRoot: repositoryRoot)
    }

    /// A table cell: pipes escaped and line breaks flattened, so a message cannot break the table.
    static func cell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }

    /// `Projects/Module/Tests/X.swift:42` — the root stripped when it prefixes the path. Shared by the
    /// failed-tests (``TestRunResults``) and build-errors tables.
    static func location(file: String?, line: Int?, repositoryRoot: String) -> String {
        guard let file, !file.isEmpty else {
            return ""
        }
        let prefix = repositoryRoot.hasSuffix("/") ? repositoryRoot : repositoryRoot + "/"
        let relative = !repositoryRoot.isEmpty && file.hasPrefix(prefix) ? String(file.dropFirst(prefix.count)) : file
        return line.map { "\(relative):\($0)" } ?? relative
    }

    func location(file: String?, line: Int?) -> String {
        Self.location(file: file, line: line, repositoryRoot: repositoryRoot)
    }
}
