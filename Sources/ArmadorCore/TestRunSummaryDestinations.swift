//
//  TestRunSummaryDestinations.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Where `armador test`'s Markdown run summary goes (TC-75). Always to `build/TestSummary-<label>.md`
//  (``TestInvocation/summaryURL(label:buildDir:)``), overwritten by each run — the copy Codemagic ships
//  as an artefact and a developer opens locally. And, only when the `GITHUB_STEP_SUMMARY` variable is
//  set, ALSO appended to the file it names — which is how a GitHub job's run page shows it.
//
//  `GITHUB_STEP_SUMMARY` is READ, never exported, and it is not a test-lane knob: GitHub's runner sets
//  it for every step, to a per-step file it renders on the run page, and nobody in this repo sets it.
//  It changes where a copy of the summary lands, never what the run does or how it exits — the
//  "every switch is an `armador test` flag" rule is about behaviour, and this is a delivery address
//  the host hands us. Appended, not overwritten, because the file is the STEP's: a mise task that runs
//  several `armador test` passes in one step (`test-uitests`) gets one section per pass.
//
//  Pure: the environment is injected, so a test never reads the real process environment.
//

import Foundation

public struct TestRunSummaryDestinations: Sendable, Equatable {
    /// The variable GitHub's runner sets to the current step's summary file.
    public static let stepSummaryVariable = "GITHUB_STEP_SUMMARY"

    /// `build/TestSummary-<label>.md` — written (replaced) on every run.
    public let file: URL
    /// `build/TestRun-<label>.json` — the run's record, written (replaced) beside the summary.
    public let record: URL
    /// The file `GITHUB_STEP_SUMMARY` names, to append to; `nil` when the variable is unset or empty.
    public let stepSummary: URL?

    public init(label: String, buildDir: URL, environment: [String: String]) {
        file = TestInvocation.summaryURL(label: label, buildDir: buildDir)
        record = TestRunRecord.fileURL(label: label, buildDir: buildDir)
        let path = environment[Self.stepSummaryVariable] ?? ""
        stepSummary = path.isEmpty ? nil : URL(fileURLWithPath: path)
    }
}
