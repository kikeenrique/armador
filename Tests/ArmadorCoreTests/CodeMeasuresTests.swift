//
//  CodeMeasuresTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("CodeMeasures")
struct CodeMeasuresTests {
    private static let sitrepJSON = Data("""
    {
      "scanStats": {
        "scannedFiles": 1186,
        "longestType": { "value": 1423, "name": "PersistenceStoreSuites" },
        "longestFile": { "value": 779, "name": "FeatureSample3DUITests.swift" },
        "totalLinesOfCode": 111011,
        "totalStrippedLinesOfCode": 97807
      },
      "inheritances": [ { "value": 142, "name": "SwiftUI.View" } ],
      "objects": { "extensions": 309, "protocols": 49, "enums": 174, "structs": 746, "classes": 152 }
    }
    """.utf8)

    private static let splits: [SwiftFileCategory: CodeSplit] = [
        .production: CodeSplit(files: 664, lines: 52612),
        .tests: CodeSplit(files: 349, lines: 42337),
        .tooling: CodeSplit(files: 170, lines: 15983)
    ]

    private static func measures(sitrep: SitrepReport?) -> CodeMeasures {
        CodeMeasures(date: "2026-09-11",
                     commit: "2bf30e5d",
                     branch: "develop",
                     sitrep: sitrep,
                     splits: splits)
    }

    @Test("joins sitrep's counts with the native split into one row")
    func fromSitrep() throws {
        // Given: a decoded sitrep document and an aggregated split.
        let report = try SitrepReport.parse(Self.sitrepJSON)

        // When: the row is assembled.
        let row = Self.measures(sitrep: report)

        // Then: both sources are present, each under its own field.
        #expect(row.scannedFiles == 1186)
        #expect(row.sourceLines == 97807)
        #expect(row.swiftUIViews == 142)
        #expect(row.production == CodeSplit(files: 664, lines: 52612))
        #expect(row.longestFile == "FeatureSample3DUITests.swift (779)")
        #expect(row.longestType == "PersistenceStoreSuites (1423)")
        #expect(row.hasTypeCounts)
    }

    @Test("without sitrep every type cell renders `?` while the split still reports")
    func withoutSitrep() {
        // Given/When: the row built from a nil sitrep — the degraded path.
        let row = Self.measures(sitrep: nil)

        // Then: the git-sourced half survives and the sitrep half is honestly unknown.
        #expect(row.scannedFiles == nil)
        #expect(row.longestFile == "?")
        #expect(row.longestType == "?")
        #expect(!row.hasTypeCounts)
        #expect(row.humanReadable.contains("files (sitrep): ?"))
        #expect(row.humanReadable.contains("52612 lines in 664 files"))
    }

    @Test("the human report is aligned key: value lines with no trailing newline")
    func humanReport() throws {
        // Given: a complete row.
        let row = try Self.measures(sitrep: SitrepReport.parse(Self.sitrepJSON))

        // When: it is rendered for a terminal.
        let text = row.humanReadable

        // Then: it opens on the date, names every source, and ends without a blank line.
        #expect(text.hasPrefix("date:"))
        #expect(text.contains("commit:"))
        #expect(text.contains("SwiftUI views:"))
        #expect(!text.hasSuffix("\n"))
    }

    @Test("the JSON shape round-trips, carrying the per-category file counts the table omits")
    func jsonRoundTrip() throws {
        // Given: a complete row.
        let row = try Self.measures(sitrep: SitrepReport.parse(Self.sitrepJSON))

        // When: it is encoded and read back.
        let json = try row.jsonReport()
        let decoded = try JSONDecoder().decode(CodeMeasures.self, from: Data(json.utf8))

        // Then: nothing was lost, and the JSON-only fields are in the text.
        #expect(decoded == row)
        #expect(json.contains("\"branch\" : \"develop\""))
        #expect(json.contains("\"files\" : 664"))
    }
}
