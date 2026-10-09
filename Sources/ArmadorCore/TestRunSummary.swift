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
//  AGENTS.md § CI/CD Pipeline) as checked against the `.xcresult`'s attempts
//  (``FlakyTestReconciliation``, TC-104), the slow tests and the near-allowance list.
//  ``TestRunSummaryDestinations`` says where it goes.
//
//  WHERE EACH FIGURE COMES FROM. The counts, the Failed table and the expected failures come from the
//  lane's `.xcresult` (``TestRunResults``, TC-106) — xcsift's reading of the raw log proved wrong in both
//  directions (TC-82, TC-104) — and fall back to xcsift, marked "(from the log — result bundle
//  unreadable)", only when the bundle could not be read. The build errors (a failed compile writes no
//  test results), the slow tests and the near-allowance list are xcsift's reading of the raw log and say
//  so; the build errors are shown only when the bundle records no test, and never list a test assertion
//  (``TestRunBuildErrors``). The timing line marks its own fallback. The bundle's figures are unmarked. Still the index, never
//  the evidence: the summary ends by naming the `.xcresult` and the raw log, and triage starts from
//  those. Its status is armador's own verdict (``TestLaneStatus``), never xcsift's `status` field.
//
//  THE RECORD IS THE SOURCE. This type gathers the run's inputs and builds its ``TestRunRecord``
//  (`TestRunSummary+Record.swift`), written as `build/TestRun-<label>.json`; ``markdown`` is that
//  record's rendering (`TestRunRecord+Markdown.swift`), so the summary is one view of the record.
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
    /// The counts, Failed table and expected failures — the bundle's, or xcsift's marked fallback.
    public let results: TestRunResults
    /// The run's identity the figures do not carry: session, UTC start and end, test plan, CI run.
    public let context: TestRunContext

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

    /// The whole document, ending in a newline so appended sections stay separate — the rendering of
    /// ``record``, so the summary and the record a run writes can never disagree.
    public var markdown: String {
        record.markdown
    }

    public init(timing: TestLaneTiming,
                scheme: String,
                status: TestLaneStatus,
                report: XcsiftTestReport?,
                nearAllowance: NearAllowanceCheck,
                slowThreshold: TimeInterval,
                repositoryRoot: String,
                flaky: FlakyTestReconciliation? = nil,
                bundle: XcresultTestCases? = nil,
                context: TestRunContext = TestRunContext()) {
        self.timing = timing
        self.scheme = scheme
        self.status = status
        self.report = report
        self.nearAllowance = nearAllowance
        self.slowThreshold = max(0, slowThreshold)
        self.repositoryRoot = repositoryRoot
        // No reconciliation given: xcsift's list, unconfirmed — exactly what an unreadable bundle gives.
        self.flaky = flaky ?? FlakyTestReconciliation(xcsiftFlakyTests: report?.flakyTests ?? [], bundle: nil)
        // No bundle given: xcsift's counts and failed list, marked — exactly what an unreadable bundle gives.
        results = TestRunResults(bundle: bundle, report: report, repositoryRoot: repositoryRoot)
        self.context = context
    }

    /// A table cell: pipes escaped and line breaks flattened, so a message cannot break the table.
    static func cell(_ text: String) -> String {
        text.replacingOccurrences(of: "|", with: "\\|")
            .replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }

    /// `Projects/Module/Tests/X.swift:42` — the root stripped when it prefixes the path. Shared by the
    /// failed-tests (``TestRunResults``) and build-errors (``TestRunBuildErrors``) tables.
    static func location(file: String?, line: Int?, repositoryRoot: String) -> String {
        guard let file, !file.isEmpty, let relative = relativePath(file, repositoryRoot: repositoryRoot) else {
            return ""
        }
        return line.map { "\(relative):\($0)" } ?? relative
    }

    /// The path with the repository root stripped when it prefixes it; anything else unchanged.
    static func relativePath(_ file: String?, repositoryRoot: String) -> String? {
        guard let file else {
            return nil
        }
        let prefix = repositoryRoot.hasSuffix("/") ? repositoryRoot : repositoryRoot + "/"
        return !repositoryRoot.isEmpty && file.hasPrefix(prefix) ? String(file.dropFirst(prefix.count)) : file
    }
}
