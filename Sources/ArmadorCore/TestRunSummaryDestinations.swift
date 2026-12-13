//
//  TestRunSummaryDestinations.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where `armador test`'s run summary and its record go: the two `build/` files every run replaces
/// and, on GitHub, the step summary.
///
/// The step summary is appended to, never replaced, because the file is the step's: a task that runs
/// several passes in one step gets one section each, and a push run with no PR to comment on still
/// shows its results. `GITHUB_STEP_SUMMARY` is a delivery address the runner sets, not a lane switch;
/// the command layer reads it and passes the path in, so a test needs no process environment.
public struct TestRunSummaryDestinations: Sendable, Equatable {
    /// The variable GitHub's runner sets to the current step's summary file. Read by the command layer.
    public static let stepSummaryVariable = "GITHUB_STEP_SUMMARY"

    /// `build/TestSummary-<label>.md` — written (replaced) on every run.
    public let file: URL
    /// `build/TestRun-<label>.json` — the run's record, written (replaced) beside the summary.
    public let record: URL
    /// The step-summary file to append the same Markdown to; `nil` when no path (or an empty one) was
    /// given — a local run, Codemagic.
    public let stepSummary: URL?

    public init(label: String, buildDir: URL, stepSummaryPath: String? = nil) {
        file = TestInvocation.summaryURL(label: label, buildDir: buildDir)
        record = TestRunRecord.fileURL(label: label, buildDir: buildDir)
        let path = stepSummaryPath ?? ""
        stepSummary = path.isEmpty ? nil : URL(fileURLWithPath: path)
    }
}
