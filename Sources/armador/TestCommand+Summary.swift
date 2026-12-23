//
//  TestCommand+Summary.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  What `armador test` prints and writes after xcodebuild has finished: the near-allowance warning, the
//  run summary, the result bundle's figures and the warnings the bundle and the raw log support
//  (specs/build-and-commands.md § After every run). Internal rather than private only because they live
//  in their own file.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// What a finished run left to read: xcsift's document of the raw log, the result bundle's test tree,
/// the raw log itself and the warnings held back from xcsift. Each read is best-effort; a missing one is
/// `nil`.
struct TestRunReadings {
    let report: XcsiftTestReport?
    let bundle: XcresultTestCases?
    let rawLog: URL
    let letThroughWarnings: [String]

    /// The readings, with the result bundle at `bundle` read once.
    static func read(report: XcsiftTestReport?,
                     bundle: URL,
                     rawLog: URL,
                     letThroughWarnings: [String]) async -> Self {
        await Self(report: report,
                   bundle: XcresultTestCasesPass.read(bundle: bundle),
                   rawLog: rawLog,
                   letThroughWarnings: letThroughWarnings)
    }
}

extension TestCommand {
    /// The near-allowance lines: a `⚠︎` report is a warning, its test lines in the same message; the
    /// other answers are info.
    func printNearAllowance(invocation: TestInvocation, readings: TestRunReadings) {
        let lines = invocation.nearAllowanceCheck.warningLines(for: readings.report,
                                                               recordedTests: readings.bundle?.all.count)
        let level: Logger.Level = lines.first?.hasPrefix("⚠︎") == true ? .warning : .info
        ArmadorLog.diagnostics.log(level: level, "\(lines.joined(separator: "\n"))")
    }

    /// Reads the bundle's attempts, prints what they say, then builds the run's record and writes it to
    /// `build/TestRun-<label>.json`, and its Markdown rendering to `build/TestSummary-<label>.md`, plus
    /// the GitHub step summary when the runner set one, and prints the bundle's counts and failed tests
    /// (`TestRunConsoleLines`) and what else the bundle and the log say. Best-effort: it cannot change
    /// the exit code.
    func publishSummary(timing: TestLaneTiming,
                        invocation: TestInvocation,
                        readings: TestRunReadings,
                        status: TestLaneStatus,
                        context: TestRunContext) {
        let layout = ReleaseLayout.fromEnvironment()
        // The bundle's tests check xcsift's `flaky_tests` against the recorded attempts and give the
        // summary its counts and Failed table; `nil` falls back to xcsift's, marked as such.
        let flaky = FlakyTestReconciliation(xcsiftFlakyTests: readings.report?.flakyTests ?? [], bundle: readings.bundle)
        for line in flaky.lines {
            ArmadorLog.diagnostics.log(level: line.hasPrefix("⚠︎") ? .warning : .info, "\(line)")
        }
        let summary = TestRunSummary(timing: timing,
                                     scheme: invocation.scheme,
                                     status: status,
                                     report: readings.report,
                                     nearAllowance: invocation.nearAllowanceCheck,
                                     slowThreshold: invocation.slowThreshold,
                                     repositoryRoot: layout.root.path,
                                     flaky: flaky,
                                     bundle: readings.bundle,
                                     letThroughWarnings: readings.letThroughWarnings,
                                     context: context)
        // `GITHUB_STEP_SUMMARY` is a delivery address GitHub's runner sets per step, not a lane switch;
        // read here so the core type never reads the environment.
        let stepSummaryPath = ProcessInfo.processInfo.environment[TestRunSummaryDestinations.stepSummaryVariable]
        let destinations = TestRunSummaryDestinations(label: runLabel,
                                                      buildDir: layout.buildDir,
                                                      stepSummaryPath: stepSummaryPath)
        TestRunSummaryPublisher.publish(summary.record, to: destinations)
        // Printed last, after xcsift's closing block, so the counts a reader ends on are the bundle's.
        TestRunSummaryPublisher.print(TestRunConsoleLines(results: summary.results,
                                                          buildOnly: context.buildOnly,
                                                          runnerRelaunches: runnerRelaunches(rawLog: readings.rawLog)))
        printOnlyTestingCoverage(invocation: invocation, bundle: readings.bundle)
    }

    /// How many times the raw log says xcodebuild relaunched the test runner; an unreadable log counts
    /// none. Latin-1 decodes any byte, and the marker is ASCII, so a stray invalid UTF-8 byte in the log
    /// cannot hide it.
    func runnerRelaunches(rawLog: URL) -> Int {
        guard let data = try? Data(contentsOf: rawLog),
              let log = String(bytes: data, encoding: .utf8) ?? String(bytes: data, encoding: .isoLatin1) else {
            return 0
        }
        return XcodebuildRunnerRelaunch.count(inLog: log)
    }

    /// One warning per `-only-testing` selector that matched no test the bundle records as run; nothing
    /// without a selector or without a readable bundle.
    func printOnlyTestingCoverage(invocation: TestInvocation, bundle: XcresultTestCases?) {
        guard invocation.scopesWithOnlyTesting, let bundle else {
            return
        }
        let coverage = OnlyTestingCoverage(selectors: OnlyTestingCoverage.selectors(in: invocation.extraArguments),
                                           bundle: bundle)
        for line in coverage.lines {
            ArmadorLog.diagnostics.warning("\(line)")
        }
    }
}
