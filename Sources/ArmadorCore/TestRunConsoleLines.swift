//
//  TestRunConsoleLines.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `armador test` prints after the run summary is written: the counts line, the failed tests' names
/// and, when xcsift and the `.xcresult` disagree on the failed count, one warning.
///
/// The figures are ``TestRunResults``': the bundle's when it was readable, xcsift's marked fallback
/// otherwise. They follow xcsift's own closing block on the console, so the last counts a reader sees
/// are the bundle's — xcsift's can say `failed_tests: 0` on a red run (gotchas § *xcsift's closing block
/// can say `failed_tests: 0` on a failed run*).
public struct TestRunConsoleLines: Sendable, Equatable {
    /// The run's figures and their source.
    public let results: TestRunResults
    /// A build-for-testing run executes no test, so it has no figures to print.
    public let buildOnly: Bool

    /// The counts line, then on a red run one line per failed test, at most
    /// ``TestRunSummary/failedTestLimit`` of them and a closing `… and N more`. Empty on a build-for-testing run.
    public var lines: [String] {
        guard !buildOnly else {
            return []
        }
        let failures = results.failures
        let shown = failures.prefix(TestRunSummary.failedTestLimit)
        let rest = failures.count - shown.count
        return [countsLine]
            + shown.map(failureLine)
            + (rest > 0 ? ["  … and \(rest) more"] : [])
    }

    /// `▶ results (result bundle): 41 passed · 3 failed · 0 skipped`, xcsift's marked fallback, or the
    /// line saying neither source gave figures.
    public var countsLine: String {
        guard let counts = results.counts else {
            return "▶ results: none — the result bundle was unreadable and the log gave no xcsift summary"
        }
        // Counts with no bundle are xcsift's: `TestRunResults` reads the bundle first.
        guard results.source == .bundle else {
            return "▶ results (xcsift's reading of the log — result bundle unreadable): "
                + "\(counts.passed) passed · \(counts.failed) failed"
        }
        let expected = counts.expectedFailures ?? 0
        let other = counts.other ?? 0
        return "▶ results (result bundle): \(counts.passed) passed · \(counts.failed) failed · \(counts.skipped ?? 0) skipped"
            + (expected > 0 ? " · \(expected) expected failure\(expected == 1 ? "" : "s")" : "")
            + (other > 0 ? " · \(other) with another result" : "")
    }

    /// `⚠︎ xcsift counted N failed tests; the result bundle records M`, or `nil` when they agree, when the
    /// bundle was unreadable (then the figures already are xcsift's) or when xcsift gave no document.
    ///
    /// The failed count only: xcsift's passed count miscounts routinely, in both directions
    /// (``XcresultTestCounts``), so a passed-count warning would fire on ordinary green runs and drown the
    /// one that matters.
    /// A failed count can still differ for a known reason — a retried test's failed attempts stay in the
    /// log — and the warning stands then too: the bundle's figure is the run's.
    ///
    /// After a relaunch of the test runner the log holds the old process's failures beside the reruns', so
    /// the line names the relaunch as the likely cause.
    ///
    /// The bundle also records a test runner that could not be installed or launched as a failed entry
    /// (``XcresultTestCase/isRunnerError``), which xcsift does not count: the line says how many of the
    /// failures are runners, not tests.
    public var disagreementWarning: String? {
        guard !buildOnly, let bundle = results.bundle, let report = results.report else {
            return nil
        }
        let recorded = XcresultTestCounts(bundle).failed
        guard report.failedCount != recorded else {
            return nil
        }
        let counted = report.failedCount == 1 ? "1 failed test" : "\(report.failedCount) failed tests"
        let line = "⚠︎ xcsift counted \(counted); the result bundle records \(recorded)"
            + (recorded > report.failedCount ? Self.runnerErrorClause(count: bundle.all.count { $0.isRunnerError }) : "")
        guard runnerRelaunches > 0 else {
            return line
        }
        return line + " — the test runner was relaunched \(Self.times(runnerRelaunches)) and the tests after "
            + "the failing one ran again; the result bundle's figure is the one to trust"
    }

    /// `⚠︎ the test runner was relaunched N time(s) …`, whenever the raw log says xcodebuild relaunched it,
    /// or `nil`. Printed whether or not the counts disagree: a relaunch reruns tests, so a state a suite
    /// keeps is rebuilt and what a failed test left in the runner's temporary folder is gone.
    public var relaunchWarning: String? {
        guard !buildOnly, runnerRelaunches > 0 else {
            return nil
        }
        return "⚠︎ the test runner was relaunched \(Self.times(runnerRelaunches)) after an unexpected exit, crash "
            + "or test timeout; the tests after the one it stopped in ran again in a new runner"
    }

    /// `⚠︎ N passed tests recorded M warnings:` (`at least M` when a group stays unlisted) and one line
    /// per warning, at most
    /// ``TestRunSummary/failedTestLimit`` of them and a closing `… and N more`; empty when no passed test
    /// recorded one, without a bundle, or on a build-for-testing run. A warning never fails a test: an
    /// assertion of the other test framework is one, so a helper that no longer guards is seen here.
    public var passedTestWarningLines: [String] {
        guard !buildOnly, let bundle = results.bundle else {
            return []
        }
        let warned = bundle.all.filter { !$0.warningsOnPass.isEmpty }
        let entries = warned.flatMap { test in test.warningsOnPass.map { (test: test.displayName, issue: $0) } }
        guard !entries.isEmpty else {
            return []
        }
        let shown = entries.prefix(TestRunSummary.failedTestLimit)
        let rest = entries.count - shown.count
        let tests = warned.count == 1 ? "1 passed test" : "\(warned.count) passed tests"
        // A group the bundle did not list is one line but at least two warnings, so with one the count
        // is a lower bound and says so.
        let groups = warned.reduce(0) { $0 + $1.unlistedRuntimeWarningGroups }
        let count = entries.count + groups
        let bound = groups > 0 ? "at least " : ""
        let warnings = count == 1 ? "1 warning" : "\(bound)\(count) warnings"
        return ["⚠︎ \(tests) recorded \(warnings) (a warning does not fail a test):"]
            + shown.map { warningLine(test: $0.test, issue: $0.issue) }
            + (rest > 0 ? ["  … and \(rest) more"] : [])
    }

    /// How many times xcodebuild relaunched the test runner, read from the raw log
    /// (``XcodebuildRunnerRelaunch``).
    public let runnerRelaunches: Int

    public init(results: TestRunResults, buildOnly: Bool = false, runnerRelaunches: Int = 0) {
        self.results = results
        self.buildOnly = buildOnly
        self.runnerRelaunches = runnerRelaunches
    }

    /// What the disagreement warning adds when `count` of the bundle's failures are runner errors; empty
    /// for none.
    static func runnerErrorClause(count: Int) -> String {
        guard count > 0 else {
            return ""
        }
        let what = count == 1
            ? "1 of them is a test runner that could not be installed or launched, not a test"
            : "\(count) of them are test runners that could not be installed or launched, not tests"
        return " — \(what): look at which targets the test plan lists for this platform, "
            + "or select them with -only-testing:<target>"
    }

    /// `once`, `2 times`.
    static func times(_ count: Int) -> String {
        count == 1 ? "once" : "\(count) times"
    }

    /// `  ⚠︎ <test> — <message> — <file:line>`; the location only when the bundle gives one.
    func warningLine(test: String, issue: XcresultFailureMessage) -> String {
        let place = TestRunSummary.location(file: issue.file, line: issue.line, repositoryRoot: results.repositoryRoot)
        let location = place.isEmpty ? "" : " — \(TestRunSummary.bounded(place))"
        return "  ⚠︎ \(TestRunSummary.bounded(test)) — \(TestRunSummary.bounded(issue.message))\(location)"
    }

    /// `  ✗ <test> — <file:line>`; the location only when the source gives one. Both bounded like a
    /// summary cell, so a long name cannot flood the console.
    func failureLine(_ failure: TestRunRecord.Failure) -> String {
        let place = TestRunSummary.location(file: failure.file, line: failure.line, repositoryRoot: "")
        let location = place.isEmpty ? "" : " — \(TestRunSummary.bounded(place))"
        return "  ✗ \(TestRunSummary.bounded(failure.test))\(location)"
    }
}
