//
//  CodeMeasuresTableTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("CodeMeasuresTable")
struct CodeMeasuresTableTests {
    private static func measures(commit: String, date: String = "2026-09-11") -> CodeMeasures {
        CodeMeasures(date: date,
                     commit: commit,
                     branch: "develop",
                     scannedFiles: 1186,
                     totalLines: 111_011,
                     sourceLines: 97807,
                     structs: 746,
                     classes: 152,
                     enums: 174,
                     protocols: 49,
                     extensions: 309,
                     swiftUIViews: 142,
                     longestFileName: "FeatureSample3DUITests.swift",
                     longestFileLines: 779,
                     longestTypeName: "PersistenceStoreSuites",
                     longestTypeLines: 1423,
                     production: CodeSplit(files: 664, lines: 52612),
                     tests: CodeSplit(files: 349, lines: 42337),
                     tooling: CodeSplit(files: 170, lines: 15983))
    }

    @Test("a row carries one cell per column, in the header's order")
    func rowShape() {
        // Given: a complete measurement.
        let row = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d"))

        // When: the row's cells are counted the way a markdown reader would.
        let cells = row.split(separator: "|", omittingEmptySubsequences: false).dropFirst().dropLast()

        // Then: the row and the header agree on width, and the values are where they belong.
        #expect(cells.count == CodeMeasuresTable.columns.count)
        #expect(row.hasPrefix("| 2026-09-11 | 2bf30e5d | 1186 | 111011 | 97807 | 52612 | 42337 | 15983 |"))
        #expect(row.hasSuffix("| FeatureSample3DUITests.swift (779) | PersistenceStoreSuites (1423) |"))
    }

    @Test("a missing sitrep number renders `?` in its cell, never a zero")
    func unknownCells() {
        // Given: a row measured without sitrep.
        let degraded = CodeMeasures(date: "2026-09-11",
                                    commit: "deadbeef",
                                    branch: nil,
                                    sitrep: nil,
                                    splits: [.production: CodeSplit(files: 1, lines: 2)])

        // When/Then: the type cells read `?` while the split cells still carry numbers.
        let row = CodeMeasuresTable.row(degraded)
        #expect(row.contains("| ? |"))
        #expect(row.contains("| 2 | 0 | 0 |"))
    }

    @Test("an empty document gains the header and the row")
    func emptyDocument() {
        // Given: no document at all (the first ever run).
        // When: a row is appended.
        let row = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d"))
        let document = CodeMeasuresTable.append(row: row, to: "")

        // Then: header, separator, row — and exactly one trailing newline.
        #expect(document == "\(CodeMeasuresTable.header)\n\(row)\n")
    }

    @Test("prose-only documents keep their prose and gain the table beneath it")
    func proseOnly() {
        // Given: the doc's prose with no table yet.
        let prose = "# Code measures\n\nWhat is measured, and why.\n"

        // When: the first row is appended.
        let row = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d"))
        let document = CodeMeasuresTable.append(row: row, to: prose)

        // Then: the prose is intact, a blank line separates it, and the table follows.
        #expect(document.hasPrefix("# Code measures\n\nWhat is measured, and why.\n\n|"))
        #expect(document.hasSuffix("\(row)\n"))
    }

    @Test("a second commit is inserted after the last existing row, oldest first")
    func appendsAfterTheLastRow() {
        // Given: a document that already carries one row.
        let first = CodeMeasuresTable.row(Self.measures(commit: "11111111", date: "2026-09-10"))
        let existing = CodeMeasuresTable.append(row: first, to: "# Code measures\n")

        // When: a newer commit is recorded.
        let second = CodeMeasuresTable.row(Self.measures(commit: "22222222"))
        let updated = CodeMeasuresTable.append(row: second, to: existing)

        // Then: the new row lands last, and the old one is untouched.
        let rows = updated.components(separatedBy: "\n").filter { $0.hasPrefix("| 2026-") }
        #expect(rows == [first, second])
    }

    @Test("recording the same commit twice is byte-identical — the append is idempotent")
    func sameCommitTwice() {
        // Given: a document recorded once.
        let row = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d"))
        let once = CodeMeasuresTable.append(row: row, to: "# Code measures\n")

        // When: the same commit is recorded again, even with different numbers (a re-measured run).
        let remeasured = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d", date: "2026-09-12"))
        let twice = CodeMeasuresTable.append(row: remeasured, to: once)

        // Then: nothing changed — a CI re-dispatch on the same tip produces no diff to commit.
        #expect(twice == once)
    }

    @Test("an unrelated table in the prose is not mistaken for the history")
    func ignoresOtherTables() {
        // Given: the doc's own column legend — a markdown table that is NOT the history.
        let prose = """
        # Code measures

        | Column | Meaning |
        |---|---|
        | Date | when it was recorded |

        ## History
        """

        // When: the first row is appended.
        let row = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d"))
        let document = CodeMeasuresTable.append(row: row, to: prose)

        // Then: the legend is untouched and the history starts after the prose, not inside it.
        #expect(document.contains("| Date | when it was recorded |\n"))
        #expect(document.hasSuffix("## History\n\n\(CodeMeasuresTable.header)\n\(row)\n"))
    }

    @Test("a document with no trailing newline still ends with exactly one")
    func normalisesTheTrailingNewline() {
        // Given: a document whose last line is unterminated.
        let prose = "# Code measures"

        // When: a row is appended.
        let row = CodeMeasuresTable.row(Self.measures(commit: "2bf30e5d"))
        let document = CodeMeasuresTable.append(row: row, to: prose)

        // Then: one trailing newline, not zero and not two.
        #expect(document.hasSuffix("\(row)\n"))
        #expect(!document.hasSuffix("\n\n"))
    }
}
