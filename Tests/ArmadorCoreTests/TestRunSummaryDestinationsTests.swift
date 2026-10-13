//
//  TestRunSummaryDestinationsTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunSummaryDestinations")
struct TestRunSummaryDestinationsTests {
    private let buildDir = URL(fileURLWithPath: "/repo/build")

    @Test("The build/ copy is named after the label like its xcresult and log siblings")
    func fileNaming() {
        // Given / When: a labelled run and the unlabelled full-workspace run.
        let labelled = TestRunSummaryDestinations(label: "Unit-macOS", buildDir: buildDir, environment: [:])
        let unlabelled = TestRunSummaryDestinations(label: "", buildDir: buildDir, environment: [:])

        // Then: `build/TestSummary-<label>.md`, and `build/TestSummary.md` with no label.
        #expect(labelled.file.path == "/repo/build/TestSummary-Unit-macOS.md")
        #expect(unlabelled.file.path == "/repo/build/TestSummary.md")
    }

    @Test("GITHUB_STEP_SUMMARY unset: only the build/ copy is written")
    func stepSummaryUnset() {
        // Given: an environment without GitHub's variable (a local run, Codemagic).
        let destinations = TestRunSummaryDestinations(label: "Unit",
                                                      buildDir: buildDir,
                                                      environment: ["CI": "true"])

        // When / Then: there is nothing to append to.
        #expect(destinations.stepSummary == nil)
    }

    @Test("GITHUB_STEP_SUMMARY empty: treated as unset")
    func stepSummaryEmpty() {
        // Given / When: the variable present but empty.
        let destinations = TestRunSummaryDestinations(label: "Unit",
                                                      buildDir: buildDir,
                                                      environment: ["GITHUB_STEP_SUMMARY": ""])

        // Then: no append target — an empty path is not a file.
        #expect(destinations.stepSummary == nil)
    }

    @Test("GITHUB_STEP_SUMMARY set: the build/ copy is written AND the step file is appended to")
    func stepSummarySet() {
        // Given: the per-step file GitHub's runner names.
        let destinations = TestRunSummaryDestinations(
            label: "Unit",
            buildDir: buildDir,
            environment: ["GITHUB_STEP_SUMMARY": "/runner/_temp/_runner_file_commands/step_summary_1"]
        )

        // When / Then: both destinations are known.
        #expect(destinations.file.path == "/repo/build/TestSummary-Unit.md")
        #expect(destinations.stepSummary?.path == "/runner/_temp/_runner_file_commands/step_summary_1")
    }
}
