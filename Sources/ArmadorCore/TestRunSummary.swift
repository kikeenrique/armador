//
//  TestRunSummary.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The Markdown summary `armador test` writes after every run that reaches its end, green or red.
///
/// It gathers the run's inputs and builds its ``TestRunRecord``; ``markdown`` is that record's
/// rendering. The counts, Failed table and expected failures are the `.xcresult`'s (``TestRunResults``),
/// with xcsift's reading as a marked fallback; the build errors, slow tests and near-allowance list are
/// xcsift's and say so; the status is armador's verdict (``TestLaneStatus``). Rendering never fails: a
/// missing bundle or xcsift document renders a summary that says so. What each section shows:
/// `specs/build-and-commands.md` § *After every run: the timing line, the near-allowance warning, the
/// run summary*.
public struct TestRunSummary: Sendable, Equatable {
    /// At most this many slow tests are tabled — the run page wants the head of the series, not all of
    /// it. The count of the rest is stated.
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
    /// xcsift's `flaky_tests` checked against the `.xcresult`.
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
