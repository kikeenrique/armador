//
//  TestRunSummaryBoundsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

@testable import ArmadorCore
import Foundation
import Testing

@Suite("TestRunSummary bounds")
struct TestRunSummaryBoundsTests {
    private func failure(_ index: Int, message: String = "failed") -> TestRunRecord.Failure {
        TestRunRecord.Failure(test: "Mod.Suite test\(index)",
                              message: message,
                              moreMessages: 0,
                              file: "Projects/M/Tests/T.swift",
                              line: index,
                              seconds: 0.5,
                              attempts: nil)
    }

    @Test("A cell longer than the limit is cut at a character boundary and ends in an ellipsis")
    func longCellCut() {
        // Given: a message of multi-byte characters, longer than the limit.
        let message = String(repeating: "é", count: TestRunSummary.cellCharacterLimit + 50)

        // When: it becomes a table cell.
        let cell = TestRunSummary.cell(message)

        // Then: it holds exactly the limit in characters, the last one the ellipsis.
        #expect(cell.count == TestRunSummary.cellCharacterLimit)
        #expect(cell.hasSuffix("é…"))
    }

    @Test("A cell at the limit is kept whole")
    func cellAtLimitKept() {
        // Given: a message exactly the limit long.
        let message = String(repeating: "a", count: TestRunSummary.cellCharacterLimit)

        // When: it becomes a table cell.
        let cell = TestRunSummary.cell(message)

        // Then: nothing is cut.
        #expect(cell == message)
    }

    @Test("A long failure message is cut, and a line counts the cut messages and names the bundle")
    func longFailureMessageMarked() {
        // Given: one failure whose message dumps a long value, read from the bundle.
        let long = "XCTAssertEqual failed: " + String(repeating: "x", count: 2000)

        // When: the Failed table is rendered.
        let table = TestRunRecord.failedTestLines([failure(1, message: long)], source: .bundle)
            .joined(separator: "\n")

        // Then: the row holds the cut message and the closing line says where the whole is.
        #expect(!table.contains(long))
        #expect(table.contains("…"))
        #expect(table.contains("1 message cut at \(TestRunSummary.cellCharacterLimit) characters — "
                + "the whole text is in the `.xcresult`"))
    }

    @Test("A long build error is cut, and a line counts it and names the raw log")
    func longBuildErrorMarked() {
        // Given: one build error with a very long message.
        let long = String(repeating: "note ", count: 400)

        // When: the Build errors table is rendered.
        let table = TestRunRecord.buildErrorLines([.init(message: long, file: "F.swift", line: 1)], source: .bundle)
            .joined(separator: "\n")

        // Then: the message is cut and the closing line names the raw log.
        #expect(!table.contains(long))
        #expect(table.contains("1 message cut at \(TestRunSummary.cellCharacterLimit) characters — "
                + "the whole text is in the raw log"))
    }

    @Test("More failures than the cap: the heading counts all, the table stops at the cap, a line counts the rest")
    func failuresCapped() {
        // Given: five failures more than the cap, from xcsift's fallback reading.
        let failures = (1 ... TestRunSummary.failedTestLimit + 5).map { failure($0) }

        // When: the Failed table is rendered.
        let table = TestRunRecord.failedTestLines(failures, source: .log).joined(separator: "\n")

        // Then: the last row is the cap's, and the rest are counted with where the whole list is.
        let limit = TestRunSummary.failedTestLimit
        #expect(table.contains("**Failed tests (\(limit + 5))**"))
        #expect(table.contains("| Mod.Suite test\(limit) |"))
        #expect(!table.contains("| Mod.Suite test\(limit + 1) |"))
        #expect(table.contains("+5 more — the full list is in the raw log"))
        #expect(!table.contains("message cut"), "no message was cut")
    }

    @Test("At the cap with short messages the Failed table has no closing line")
    func failuresAtCapUnchanged() {
        // Given: exactly as many failures as the cap, read from the bundle.
        let failures = (1 ... TestRunSummary.failedTestLimit).map { failure($0) }

        // When: the Failed table is rendered.
        let lines = TestRunRecord.failedTestLines(failures, source: .bundle)

        // Then: heading, blank, header, rule, every row, and the closing blank — nothing more.
        #expect(lines.count == TestRunSummary.failedTestLimit + 5)
        #expect(!lines.joined(separator: "\n").contains("more — the full list"))
    }
}
