//
//  NearAllowanceCheck.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The near-allowance warning (testing plan item 3, decided 2026-09-08): every PASSING test that spent
//  more than 70 % of the lane's default per-test execution-time allowance — the value armador passes as
//  `-default-test-execution-time-allowance`, 120 s unless `--default-allowance` moves it, so 84 s — so a
//  test drifting toward its timeout is seen before it trips it.
//
//  A WARNING, never a verdict: it prints and it lands in the run summary, and it cannot change the exit
//  code. No baseline file (owner decision; TC-19).
//
//  Where the durations come from, and why. xcsift 1.5.0, re-checked on 1.6.0, emits per-test durations
//  only as `slow_tests[]` — the tests above `--slow-threshold` — so the internal JSON pass is given a
//  threshold no higher than this one (``TestInvocation/xcsiftSummaryArguments``) and this type filters. The
//  `.xcresult` was the alternative and was rejected as the source: it is unreadable on exactly the
//  killed-run path this warning is most useful on (a run a CI timeout stopped — `reference/commands.md`
//  § triage order), whereas the tee'd raw log exists up to the moment the run died.
//
//  "Passing" is decided from the same document: a name in `failed_tests` is excluded UNLESS it is also
//  in `flaky_tests` — a test rescued by a retry did pass, and a rescued test at 100 s is the drift this
//  warning exists to show. The comparison is strict: a test at exactly the threshold is not listed.
//
//  Every test is measured against the DEFAULT allowance, never its own (TC-118). A test that raises its
//  own `executionTimeAllowance` (the three `DetailWindowUITests` flows set 300 s) can be listed while
//  far from its real limit. Its own value is not readable: xcsift does not report it, and
//  `xcresulttool get test-results tests` carries no allowance field (checked on the pinned Xcode — the
//  nodes hold name, result and duration only). So every printed share names the allowance it was
//  measured against, and a listed warning closes with a line saying a test's own allowance is not read.
//

import Foundation

public struct NearAllowanceCheck: Sendable, Equatable {
    /// The share of the default allowance, in percent, above which a passing test is listed. An
    /// integer on purpose: `120 * 70 / 100` is exactly `84`, where `120 * 0.7` is not, and the
    /// threshold's edge is asserted exactly.
    public static let percent = 70

    /// The lane's default per-test allowance in seconds; `0` means xcodebuild got none and the check is
    /// off.
    public let defaultAllowance: TimeInterval

    /// Seconds above which a passing test is listed, or `nil` when the check is off.
    public var threshold: TimeInterval? {
        defaultAllowance > 0 ? defaultAllowance * Double(Self.percent) / 100 : nil
    }

    /// `84 s (70 % of the 120 s default allowance)`, or `off (--default-allowance 0)`.
    public var thresholdSummary: String {
        guard let threshold else {
            return "off (--default-allowance 0)"
        }
        let allowance = Self.secondsText(defaultAllowance)
        return "\(Self.secondsText(threshold)) s (\(Self.percent) % of the \(allowance) s default allowance)"
    }

    public init(defaultAllowance: TimeInterval) {
        self.defaultAllowance = max(0, defaultAllowance)
    }

    /// Whole seconds when the value is whole (`84`, `120`), one decimal otherwise (`84.5`).
    static func secondsText(_ seconds: TimeInterval) -> String {
        seconds.rounded() == seconds ? String(Int(seconds)) : String(format: "%.1f", seconds)
    }

    /// The passing tests over the threshold, slowest first. Empty when the check is off.
    public func tests(in report: XcsiftTestReport) -> [XcsiftTestReport.TimedTest] {
        guard let threshold else {
            return []
        }
        let rescued = Set(report.flakyTests)
        let failed = Set(report.failedTests.map(\.test)).subtracting(rescued)
        return report.slowTests
            .filter { $0.duration > threshold && !failed.contains($0.test) }
            .sorted { $0.duration > $1.duration }
    }

    /// A listed test's share of the allowance it was measured against — always the default, named so a
    /// reader can discount a test that sets its own: `101.2 s, 84 % of the 120 s default allowance`.
    public func shareText(_ test: XcsiftTestReport.TimedTest) -> String {
        let percent = defaultAllowance > 0 ? Int((test.duration / defaultAllowance * 100).rounded()) : 0
        let allowance = Self.secondsText(defaultAllowance)
        return "\(TestLaneTiming.secondsText(test.duration)) s, \(percent) % of the \(allowance) s default allowance"
    }

    /// The line closing a listed warning: the check cannot see a test's own `executionTimeAllowance`.
    public static let ownAllowanceNote =
        "    (measured against the default; a test that sets its own executionTimeAllowance is not read)"

    /// The lines printed after the run. Always at least one, so a log states the check ran and what it
    /// found rather than leaving silence to be read as "nothing to report".
    ///
    /// - Parameter report: the parsed xcsift document, or `nil` when none could be read.
    public func warningLines(for report: XcsiftTestReport?) -> [String] {
        guard threshold != nil else {
            return ["▶ near allowance: \(thresholdSummary)"]
        }
        guard let report else {
            return ["▶ near allowance: unknown — no xcsift summary could be read"]
        }
        let listed = tests(in: report)
        guard !listed.isEmpty else {
            return ["✓ near allowance: no passing test over \(thresholdSummary)"]
        }
        let noun = listed.count == 1 ? "passing test" : "passing tests"
        return ["⚠︎ near allowance: \(listed.count) \(noun) over \(thresholdSummary):"]
            + listed.map { "    \($0.test) — \(shareText($0))" }
            + [Self.ownAllowanceNote]
    }
}
