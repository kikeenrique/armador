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
        let labelled = TestRunSummaryDestinations(label: "Unit-macOS", buildDir: buildDir)
        let unlabelled = TestRunSummaryDestinations(label: "", buildDir: buildDir)

        // Then: `build/TestSummary-<label>.md`, and `build/TestSummary.md` with no label.
        #expect(labelled.file.path == "/repo/build/TestSummary-Unit-macOS.md")
        #expect(unlabelled.file.path == "/repo/build/TestSummary.md")
    }

    @Test("The summary and its record sit side by side in build/, the only two destinations")
    func summaryAndRecordAreSiblings() {
        // Given / When: one labelled run's destinations.
        let destinations = TestRunSummaryDestinations(label: "Unit", buildDir: buildDir)

        // Then: both files land in the same build/ folder, named after the same label.
        #expect(destinations.file.path == "/repo/build/TestSummary-Unit.md")
        #expect(destinations.record.path == "/repo/build/TestRun-Unit.json")
        #expect(destinations.file.deletingLastPathComponent() == destinations.record.deletingLastPathComponent(),
                "The record must sit beside the summary it renders")
    }
}
