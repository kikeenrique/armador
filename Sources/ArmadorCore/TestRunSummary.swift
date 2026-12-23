//
//  TestRunSummary.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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

    /// At most this many failed tests are tabled — past a few dozen the run page stops being an index
    /// and the step summary grows without bound. The count of the rest is stated.
    public static let failedTestLimit = 30

    /// At most this many characters of a table cell are kept — enough for a whole assertion message, while
    /// a dumped value or a stack of notes cannot swell the summary. A cut cell ends in an ellipsis and the
    /// table states how many were cut.
    public static let cellCharacterLimit = 400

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
    /// The log lines held back from xcsift because the run lets them through
    /// (``AssetCatalogTraitSetWarning``), as the log has them.
    public let letThroughWarnings: [String]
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
                letThroughWarnings: [String] = [],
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
        self.letThroughWarnings = letThroughWarnings
        self.context = context
    }

    /// A table cell: cut to ``cellCharacterLimit`` characters, pipes escaped and line breaks flattened, so a
    /// message can neither break the table nor swell it. The cut counts characters, never bytes, so it never
    /// splits one.
    static func cell(_ text: String) -> String {
        bounded(text).replacingOccurrences(of: "|", with: "\\|")
    }

    /// ``cell(_:)`` without the Markdown escaping: cut to ``cellCharacterLimit`` characters and line breaks
    /// flattened — the bound a console line shares with a summary cell (``TestRunConsoleLines``).
    static func bounded(_ text: String) -> String {
        let kept = isCut(text) ? String(text.prefix(cellCharacterLimit - 1)) + "…" : text
        return kept.replacingOccurrences(of: "\r", with: " ")
            .replacingOccurrences(of: "\n", with: " ")
    }

    /// `true` when ``cell(_:)`` cuts the text.
    static func isCut(_ text: String) -> Bool {
        text.count > cellCharacterLimit
    }

    /// The line under a table whose cells ``cell(_:)`` cut, naming where the whole text is; empty when none was.
    static func cutNoteLines(_ texts: [String], wholeIn place: String) -> [String] {
        let cut = texts.filter(isCut).count
        guard cut > 0 else {
            return []
        }
        let subject = cut == 1 ? "1 message cut" : "\(cut) messages cut"
        return ["", "\(subject) at \(cellCharacterLimit) characters — the whole text is in \(place)"]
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
