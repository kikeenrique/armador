//
//  TestRunSummary+Record.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The run's ``TestRunRecord``, built from the summary's inputs plus the run's identity
/// (``TestRunSummary/context``).
extension TestRunSummary {
    /// The structured record `armador test` writes as `build/TestRun-<label>.json`.
    public var record: TestRunRecord {
        let slow = slowTests
        let buildErrors = TestRunBuildErrors(bundle: results.bundle, report: report, repositoryRoot: repositoryRoot)
        let buildDir = URL(fileURLWithPath: "build")
        let bundlePath = TestInvocation.resultBundleURL(label: timing.label, buildDir: buildDir).lastPathComponent
        let logPath = TestInvocation.rawLogURL(label: timing.label, buildDir: buildDir).lastPathComponent
        return TestRunRecord(schemaVersion: TestRunRecord.currentSchemaVersion,
                             label: timing.label,
                             platform: timing.platform,
                             scheme: scheme,
                             testPlan: context.testPlan,
                             startedAt: context.startedAt,
                             endedAt: context.endedAt,
                             wallSeconds: timing.wallTime,
                             testSeconds: timing.testTime,
                             testTimeSource: timing.testTimeSource,
                             outsideSeconds: timing.outsideTests,
                             status: status,
                             result: recordResult,
                             resultsSource: results.source,
                             counts: results.counts,
                             failures: results.failures,
                             expectedFailures: results.expectedFailures,
                             buildErrors: buildErrors.recordErrors,
                             flaky: TestRunRecord.Flaky(confirmed: flaky.confirmed,
                                                        unconfirmed: flaky.unconfirmed,
                                                        notFlaky: flaky.dropped,
                                                        checkedAgainstBundle: flaky.bundleRead),
                             slowest: slowest,
                             slowThresholdSeconds: slowThreshold,
                             slowTests: slow.prefix(Self.slowTestLimit).map(Self.timed),
                             slowTestCount: slow.count,
                             defaultAllowanceSeconds: nearAllowance.defaultAllowance,
                             nearAllowanceChecked: nearAllowanceChecked,
                             nearAllowance: nearAllowanceTests.map(Self.timed),
                             xcresultPath: "build/\(bundlePath)",
                             rawLogPath: "build/\(logPath)",
                             sessionID: context.sessionID,
                             ci: context.ci,
                             buildOnly: context.buildOnly ? true : nil,
                             letThroughWarnings: letThroughWarnings.isEmpty ? nil : letThroughWarnings.compactMap {
                                 Self.relativePath($0, repositoryRoot: repositoryRoot)
                             })
    }

    /// `unreadable` whenever the bundle could not be read; otherwise the exit verdict.
    var recordResult: TestRunRecord.Result {
        guard results.source == .bundle else {
            return .unreadable
        }
        return status == .success ? .passed : .failed
    }

    /// The slowest tests of the run: every test's duration in the bundle, or xcsift's slow list when the
    /// bundle could not be read. Slowest first, at most ``TestRunRecord/slowestLimit``.
    var slowest: [TestRunRecord.TimedTest] {
        let timed: [TestRunRecord.TimedTest] = if let bundle = results.bundle {
            bundle.all.compactMap { test in
                test.duration.map { TestRunRecord.TimedTest(name: test.displayName, seconds: $0) }
            }
        } else {
            (report?.slowTests ?? []).map(Self.timed)
        }
        return Array(timed.sorted { $0.seconds > $1.seconds }.prefix(TestRunRecord.slowestLimit))
    }

    /// Whether the near-allowance check can run: it is on, and there is an xcsift document to read.
    var nearAllowanceChecked: Bool {
        nearAllowance.threshold != nil && report != nil
    }

    /// The passing tests near the allowance; empty when there are none or the check could not run.
    var nearAllowanceTests: [XcsiftTestReport.TimedTest] {
        guard nearAllowanceChecked, let report else {
            return []
        }
        return nearAllowance.tests(in: report)
    }

    static func timed(_ test: XcsiftTestReport.TimedTest) -> TestRunRecord.TimedTest {
        TestRunRecord.TimedTest(name: test.test, seconds: test.duration)
    }
}
