//
//  StepSummarySectionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("StepSummarySection")
struct StepSummarySectionTests {
    /// A heading and a 200-row slow-test table: longer than the truncation notice, as a real cut is.
    private let markdown = "### ✓ success — Unit · iOS\n\n| Test | Duration |\n|---|---|\n"
        + (1 ... 200).map { "| Suite test\($0) | \($0) s |\n" }.joined()
    private let fileName = "TestSummary-Unit.md"

    @Test("GitHub's per-step limit is 1 MiB")
    func limitIsOneMebibyte() {
        // Given/When/Then: the documented limit, in bytes.
        #expect(StepSummarySection.byteLimit == 1_048_576)
    }

    @Test("A summary that fits is appended whole")
    func fitsWhole() throws {
        // Given: a step file that already holds another run's section, with room to spare.
        // When: the section is built.
        let section = try #require(StepSummarySection(markdown: markdown, summaryFileName: fileName, existingBytes: 500))

        // Then: the text is the summary, unchanged.
        #expect(section.text == markdown)
        #expect(!section.isTruncated)
    }

    @Test("A summary over the room left is cut at a line and closed by the notice")
    func truncatesAtLineBoundary() throws {
        // Given: a limit that leaves room for the notice and only the first lines of the summary.
        let notice = StepSummarySection.truncationNotice(summaryFileName: fileName)
        let heading = "### ✓ success — Unit · iOS\n\n"
        let limit = 100 + notice.utf8.count + heading.utf8.count

        // When: the section is built against a file already holding 100 bytes.
        let section = try #require(StepSummarySection(markdown: markdown,
                                                      summaryFileName: fileName,
                                                      existingBytes: 100,
                                                      byteLimit: limit))

        // Then: whole lines are kept, the notice closes it, and the step stays within the limit.
        #expect(section.isTruncated)
        #expect(section.text == heading + notice)
        #expect(100 + section.text.utf8.count <= limit, "The step file must never exceed GitHub's limit")
        #expect(notice.contains("build/\(fileName)"), "The notice names the file holding the whole summary")
    }

    @Test("No section at all when not even the notice fits")
    func fullStepSummary() {
        // Given/When: a step file already at the limit.
        let section = StepSummarySection(markdown: markdown,
                                         summaryFileName: fileName,
                                         existingBytes: StepSummarySection.byteLimit)

        // Then: nothing to append; the caller reports it.
        #expect(section == nil)
    }
}
