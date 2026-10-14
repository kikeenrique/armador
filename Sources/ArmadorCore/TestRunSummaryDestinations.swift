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
//  There is no third destination: the summary is no longer appended to the file GitHub's
//  `GITHUB_STEP_SUMMARY` names (TC-116 (c), an owner decision), and the type takes no environment, so it
//  cannot read that variable or any other.
//
//  Pure: no filesystem access, so a test pins the paths without touching disk.
//

import Foundation

public struct TestRunSummaryDestinations: Sendable, Equatable {
    /// `build/TestSummary-<label>.md` — written (replaced) on every run.
    public let file: URL
    /// `build/TestRun-<label>.json` — the run's record, written (replaced) beside the summary.
    public let record: URL

    public init(label: String, buildDir: URL) {
        file = TestInvocation.summaryURL(label: label, buildDir: buildDir)
        record = TestRunRecord.fileURL(label: label, buildDir: buildDir)
    }
}
