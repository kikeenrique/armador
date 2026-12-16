//
//  NearAllowanceCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The near-allowance warning: every passing test that spent more than 70 % of the run's default
/// per-test allowance, so a test drifting toward its timeout is seen before it trips. A warning only;
/// it never changes the exit code.
///
/// The durations are xcsift's `slow_tests`, its only per-test durations, so the JSON pass asks for a
/// threshold no higher than this one (``TestInvocation/xcsiftSummaryArguments``). Not the `.xcresult`,
/// because a killed run leaves it unreadable while the raw log exists up to the kill. A test a retry
/// rescued counts as passing. Every test is measured against the default allowance: a test's own
/// `executionTimeAllowance` is not readable from xcsift or `xcresulttool`, so each printed share names
/// the allowance it used. `specs/build-and-commands.md` § After every run: the timing line, the
/// near-allowance warning, the run summary.
public struct NearAllowanceCheck: Sendable, Equatable {
    /// The share of the default allowance, in percent, above which a passing test is listed. An
    /// integer on purpose: `120 * 70 / 100` is exactly `84`, where `120 * 0.7` is not, and the
    /// threshold's edge is asserted exactly.
    public static let percent = 70

    /// The line closing a listed warning: the check cannot see a test's own `executionTimeAllowance`.
    public static let ownAllowanceNote =
        "    (measured against the default; a test that sets its own executionTimeAllowance is not read)"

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

    /// The lines printed after the run. Always at least one, so a log states the check ran and what it
    /// found rather than leaving silence to be read as "nothing to report".
    ///
    /// - Parameters:
    ///   - report: the parsed xcsift document, or `nil` when none could be read.
    ///   - recordedTests: how many tests the result bundle records, or `nil` when it was unreadable. With
    ///     none recorded no test ran, and a "no passing test over" answer would read as a check passed.
    public func warningLines(for report: XcsiftTestReport?, recordedTests: Int? = nil) -> [String] {
        guard threshold != nil else {
            return ["▶ near allowance: \(thresholdSummary)"]
        }
        if recordedTests == 0 {
            return ["▶ near allowance: no test ran"]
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
