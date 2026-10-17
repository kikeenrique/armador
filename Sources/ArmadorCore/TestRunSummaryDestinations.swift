//
//  TestRunSummaryDestinations.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Where `armador test`'s Markdown run summary and its record go (TC-75): `build/TestSummary-<label>.md`
//  (``TestInvocation/summaryURL(label:buildDir:)``) and `build/TestRun-<label>.json`, each overwritten by
//  every run — the copies Codemagic ships as artefacts, GitHub's upload step ships, and a developer opens
//  locally. The PR comment (TC-115) is rendered from the record by `test-report`, not from here.
//
//  And a third, only on GitHub: the summary is APPENDED to the file `GITHUB_STEP_SUMMARY` names, which is
//  how a job's run page shows it (TC-116 (c) removed this on 2026-10-14; the owner reversed it on
//  2026-10-17 — a push or manual-lanes run has no PR to comment on, so without it the run page showed
//  none of armador's results). Appended, never replaced, because the file is the STEP's: a mise task that
//  runs several `armador test` passes in one step gets one section per pass.
//
//  `GITHUB_STEP_SUMMARY` is not a test-lane knob: GitHub's runner sets it for every step, nobody in this
//  repo exports it, and it changes where a copy of the summary lands, never what the run does or how it
//  exits. This type does not read it: the command layer reads the environment and passes the path in,
//  so a test pins every destination without touching the real process environment.
//
//  Pure: no filesystem access, so a test pins the paths without touching disk.
//

import Foundation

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
