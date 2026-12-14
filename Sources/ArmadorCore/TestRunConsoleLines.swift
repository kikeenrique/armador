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
    public var disagreementWarning: String? {
        guard !buildOnly, let bundle = results.bundle, let report = results.report else {
            return nil
        }
        let recorded = XcresultTestCounts(bundle).failed
        guard report.failedCount != recorded else {
            return nil
        }
        let counted = report.failedCount == 1 ? "1 failed test" : "\(report.failedCount) failed tests"
        return "⚠︎ xcsift counted \(counted); the result bundle records \(recorded)"
    }

    public init(results: TestRunResults, buildOnly: Bool = false) {
        self.results = results
        self.buildOnly = buildOnly
    }

    /// `  ✗ <test> — <file:line>`; the location only when the source gives one. Both bounded like a
    /// summary cell, so a long name cannot flood the console.
    func failureLine(_ failure: TestRunRecord.Failure) -> String {
        let place = TestRunSummary.location(file: failure.file, line: failure.line, repositoryRoot: "")
        let location = place.isEmpty ? "" : " — \(TestRunSummary.bounded(place))"
        return "  ✗ \(TestRunSummary.bounded(failure.test))\(location)"
    }
}
