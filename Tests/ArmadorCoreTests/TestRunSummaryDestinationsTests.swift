//
//  TestRunSummaryDestinationsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestRunSummaryDestinations")
struct TestRunSummaryDestinationsTests {
    private let buildDir = URL(fileURLWithPath: "/repo/build")

    @Test("The build/ copy is named after the label like its xcresult and log siblings")
    func fileNaming() {
        // Given/When:a labelled run and the unlabelled full-workspace run.
        let labelled = TestRunSummaryDestinations(label: "Unit-macOS", buildDir: buildDir)
        let unlabelled = TestRunSummaryDestinations(label: "", buildDir: buildDir)

        // Then: `build/TestSummary-<label>.md`, and `build/TestSummary.md` with no label.
        #expect(labelled.file.path == "/repo/build/TestSummary-Unit-macOS.md")
        #expect(unlabelled.file.path == "/repo/build/TestSummary.md")
    }

    @Test("The summary and its record sit side by side in build/")
    func summaryAndRecordAreSiblings() {
        // Given/When:one labelled run's destinations.
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: buildDir)

        // Then: both files land in the same build/ folder, named after the same label.
        #expect(destinations.file.path == "/repo/build/TestSummary-Unit.md")
        #expect(destinations.record.path == "/repo/build/TestRun-Unit.json")
        #expect(destinations.file.deletingLastPathComponent() == destinations.record.deletingLastPathComponent(),
                "The record must sit beside the summary it renders")
    }

    @Test("No step-summary path (a local run, Codemagic): only the two build/ destinations")
    func stepSummaryAbsent() {
        // Given/When:destinations built without a step-summary path.
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: buildDir)

        // Then: there is nothing to append to.
        #expect(destinations.stepSummary == nil)
    }

    @Test("An empty step-summary path is treated as absent")
    func stepSummaryEmpty() {
        // Given/When:the variable present but empty, as the command layer would pass it.
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: buildDir, stepSummaryPath: "")

        // Then: no append target — an empty path is not a file.
        #expect(destinations.stepSummary == nil)
    }

    @Test("A step-summary path adds the append target beside the build/ copies")
    func stepSummarySet() {
        // Given: the per-step file GitHub's runner names.
        let path = "/runner/_temp/_runner_file_commands/step_summary_1"

        // When: the destinations are built with it.
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: buildDir, stepSummaryPath: path)

        // Then: the build/ copies are unchanged and the step file is the third destination.
        #expect(destinations.file.path == "/repo/build/TestSummary-Unit.md")
        #expect(destinations.record.path == "/repo/build/TestRun-Unit.json")
        #expect(destinations.stepSummary?.path == path)
    }

    @Test("The variable the command layer reads is GitHub's own")
    func stepSummaryVariableName() {
        // Given/When/Then:the name GitHub's runner sets for every step.
        #expect(TestRunSummaryDestinations.stepSummaryVariable == "GITHUB_STEP_SUMMARY")
    }
}
