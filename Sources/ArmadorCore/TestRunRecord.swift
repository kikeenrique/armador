//
//  TestRunRecord.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The structured record of one `armador test` run, `build/TestRun-<label>.json`, written on every path
/// that writes the summary.
///
/// The Markdown summary is rendered from it (``markdown``), so the two cannot disagree. It holds every
/// figure ``TestRunSummary`` renders plus the run's identity, its session (``TestSession``) and, on
/// GitHub Actions, its run (``CIRun``). Paths are repository-relative, so no machine-local path is
/// recorded. A field is added to a schema version only as an optional; renaming or retyping one moves
/// ``currentSchemaVersion``.
public struct TestRunRecord: Sendable, Equatable, Codable {
    /// The run's outcome in one word.
    public enum Result: String, Sendable, Equatable, Codable {
        /// The run exited 0, and the `.xcresult` was read.
        case passed
        /// The run exited non-zero, and the `.xcresult` was read.
        case failed
        /// The `.xcresult` could not be read — the figures are xcsift's, or there are none. ``status``
        /// still says how the run exited.
        case unreadable
    }

    /// Where the counts, the failures and the expected failures came from.
    public enum ResultsSource: String, Sendable, Equatable, Codable {
        /// The lane's `.xcresult` — the source of truth.
        case bundle
        /// xcsift's reading of the raw log, because the bundle could not be read.
        case log
        /// Neither could be read.
        case none
    }

    /// The test counts. From the log, only `passed` and `failed` are known, so the rest are `nil`.
    public struct Counts: Sendable, Equatable, Codable {
        public let passed: Int
        public let failed: Int
        public let skipped: Int?
        public let expectedFailures: Int?
        /// Tests whose final result is none of the four known ones.
        public let other: Int?
    }

    /// One failed test: its first failure message and how many more it had, where the first one was
    /// raised (repository-relative), its duration and — for a test the bundle ran more than once — how
    /// many attempts it had.
    public struct Failure: Sendable, Equatable, Codable {
        public let test: String
        public let message: String
        public let moreMessages: Int
        public let file: String?
        public let line: Int?
        public let seconds: Double?
        public let attempts: Int?
    }

    /// A test whose only issues were expected — never a failure.
    public struct ExpectedFailure: Sendable, Equatable, Codable {
        public let test: String
        public let reason: String?
    }

    /// A build error from xcsift's reading of the raw log; `file` is repository-relative, or the tool's
    /// name for an error with no source location.
    public struct BuildError: Sendable, Equatable, Codable {
        public let message: String
        public let file: String?
        public let line: Int?
    }

    /// A test name and a duration in seconds.
    public struct TimedTest: Sendable, Equatable, Codable {
        public let name: String
        public let seconds: Double
    }

    /// xcsift's flaky list, checked against the `.xcresult` (``FlakyTestReconciliation``).
    public struct Flaky: Sendable, Equatable, Codable {
        /// Flaky in the bundle's own attempts.
        public let confirmed: [String]
        /// Listed by xcsift, not confirmed by the bundle.
        public let unconfirmed: [String]
        /// Listed by xcsift, contradicted by the bundle.
        public let notFlaky: [String]
        /// Whether a bundle was read to check the list against.
        public let checkedAgainstBundle: Bool
    }

    /// The GitHub Actions run this record was written in, read from the variables the runner sets for
    /// every step. Absent off GitHub.
    public struct CIRun: Sendable, Equatable, Codable {
        public let runID: String
        public let runAttempt: String?
        public let job: String?
        public let workflow: String?
        public let sha: String?
        public let refName: String?
        public let headRef: String?

        /// `nil` unless `GITHUB_RUN_ID` is set and non-empty.
        public init?(environment: [String: String]) {
            func value(_ name: String) -> String? {
                environment[name].flatMap { $0.isEmpty ? nil : $0 }
            }
            guard let runID = value("GITHUB_RUN_ID") else {
                return nil
            }
            self.runID = runID
            runAttempt = value("GITHUB_RUN_ATTEMPT")
            job = value("GITHUB_JOB")
            workflow = value("GITHUB_WORKFLOW")
            sha = value("GITHUB_SHA")
            refName = value("GITHUB_REF_NAME")
            headRef = value("GITHUB_HEAD_REF")
        }
    }

    /// The shape this type writes.
    public static let currentSchemaVersion = 1

    /// How many of the slowest tests ``slowest`` keeps.
    public static let slowestLimit = 5

    public let schemaVersion: Int
    /// The `--label` of the run; empty for the unlabelled run.
    public let label: String
    public let platform: String
    public let scheme: String
    /// The `-testPlan` the run passed to xcodebuild, if any.
    public let testPlan: String?
    public let startedAt: Date
    public let endedAt: Date
    /// The whole invocation, on armador's monotonic clock.
    public let wallSeconds: Double
    /// The tests' duration, or `nil` when no source reported one.
    public let testSeconds: Double?
    /// Where ``testSeconds`` came from; `nil` exactly when it is.
    public let testTimeSource: TestLaneTiming.Source?
    /// `wall − tests`, unclamped; `nil` when the test time is unknown.
    public let outsideSeconds: Double?
    /// The verdict the exit code was decided from.
    public let status: TestLaneStatus
    public let result: Result
    public let resultsSource: ResultsSource
    /// `nil` when neither the bundle nor the log gave counts.
    public let counts: Counts?
    public let failures: [Failure]
    public let expectedFailures: [ExpectedFailure]
    /// Only for a build that failed — never a test issue (``TestRunBuildErrors``).
    public let buildErrors: [BuildError]
    public let flaky: Flaky
    /// The slowest tests of the run, slowest first — the bundle's durations, or xcsift's slow list when
    /// the bundle could not be read.
    public let slowest: [TimedTest]
    /// `--slow-threshold`; `0` means the slow listing is off.
    public let slowThresholdSeconds: Double
    /// The tests over ``slowThresholdSeconds``, slowest first, at most ``TestRunSummary/slowTestLimit``.
    public let slowTests: [TimedTest]
    /// How many tests were over the threshold, listed or not.
    public let slowTestCount: Int
    /// `--default-allowance`; the near-allowance threshold is a share of it.
    public let defaultAllowanceSeconds: Double
    /// Whether the near-allowance check ran — `false` when it was off or no xcsift document could be
    /// read, so "none near it" and "not checked" stay distinct.
    public let nearAllowanceChecked: Bool
    /// The passing tests near the per-test allowance, slowest first; empty when none were, or when
    /// ``nearAllowanceChecked`` is `false`.
    public let nearAllowance: [TimedTest]
    /// `build/TestResults-<label>.xcresult`.
    public let xcresultPath: String
    /// `build/xcodebuild-<label>.log`.
    public let rawLogPath: String
    public let sessionID: String
    public let ci: CIRun?
    /// `true` for a build-for-testing run, which executes no test, so its counts are no test result and
    /// a passing one stays out of the test report (``TestReportScope``); absent on a run that tested.
    public let buildOnly: Bool?
    /// The warnings the run let through (``AssetCatalogTraitSetWarning``), each a whole log line that starts
    /// with its repository-relative path; absent when there were none.
    public let letThroughWarnings: [String]?
    // swiftlint:disable:previous discouraged_optional_collection - a record without the key must still decode

    /// Whether this is a build-for-testing run.
    public var isBuildOnly: Bool {
        buildOnly == true
    }

    /// The timing line's figures, rebuilt from the record.
    public var timing: TestLaneTiming {
        TestLaneTiming(label: label,
                       platform: platform,
                       testTime: testSeconds,
                       testTimeSource: testTimeSource ?? .xcresult,
                       wallTime: wallSeconds)
    }

    /// `build/TestRun-<label>.json`, or `build/TestRun.json` for the unlabelled run.
    public static func fileURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "TestRun.json" : "TestRun-\(label).json")
    }
}
