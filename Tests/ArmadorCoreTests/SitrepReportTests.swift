//
//  SitrepReportTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("SitrepReport")
struct SitrepReportTests {
    /// A trimmed but structurally faithful `sitrep --format json` document (the `imports` array and
    /// most `inheritances` entries dropped — the decoder ignores what it does not name).
    private static let fixture = Data("""
    {
      "scanStats": {
        "scannedFiles": 1186,
        "longestType": { "value": 1423, "name": "PersistenceStoreSuites" },
        "longestFile": { "value": 779, "name": "FeatureSample3DUITests.swift" },
        "totalLinesOfCode": 111011,
        "totalStrippedLinesOfCode": 97807
      },
      "inheritances": [
        { "value": 1, "name": "UIViewController" },
        { "value": 142, "name": "SwiftUI.View" }
      ],
      "objects": {
        "extensions": 309,
        "protocols": 49,
        "enums": 174,
        "structs": 746,
        "classes": 152
      },
      "imports": [ { "value": 726, "name": "Foundation" } ]
    }
    """.utf8)

    @Test("decodes every counted field from a real sitrep document")
    func fullDocument() throws {
        // Given: the JSON sitrep emits for this repo.
        // When: it is parsed.
        let report = try SitrepReport.parse(Self.fixture)

        // Then: every cell the measures row needs is present.
        #expect(report.scanStats?.scannedFiles == 1186)
        #expect(report.scanStats?.totalLinesOfCode == 111_011)
        #expect(report.scanStats?.totalStrippedLinesOfCode == 97807)
        #expect(report.scanStats?.longestFile?.name == "FeatureSample3DUITests.swift")
        #expect(report.scanStats?.longestFile?.value == 779)
        #expect(report.scanStats?.longestType?.name == "PersistenceStoreSuites")
        #expect(report.scanStats?.longestType?.value == 1423)
        #expect(report.objects?.structs == 746)
        #expect(report.objects?.classes == 152)
        #expect(report.objects?.enums == 174)
        #expect(report.objects?.protocols == 49)
        #expect(report.objects?.extensions == 309)
    }

    @Test("reads the SwiftUI.View conformance count out of inheritances")
    func swiftUIViews() throws {
        // Given/When: the fixture, which carries two inheritance entries.
        let report = try SitrepReport.parse(Self.fixture)

        // Then: the SwiftUI one is picked by name, not by position.
        #expect(report.swiftUIViews == 142)
    }

    @Test("an empty object decodes to a report of all-nil rather than throwing")
    func emptyObject() throws {
        // Given: a valid JSON document with none of the keys we read.
        // When: it is parsed.
        let report = try SitrepReport.parse(Data("{}".utf8))

        // Then: nothing throws and every field is absent — the `?` path of the report.
        #expect(report.scanStats == nil)
        #expect(report.objects == nil)
        #expect(report.inheritances.isEmpty)
        #expect(report.swiftUIViews == nil)
    }

    @Test("a document without inheritances still decodes; the view count is nil, not zero")
    func missingInheritances() throws {
        // Given: a document where sitrep reported objects but no inheritances at all.
        let data = Data(#"{"objects": {"structs": 3}}"#.utf8)

        // When: it is parsed.
        let report = try SitrepReport.parse(data)

        // Then: the known key survives and the missing one reads "not measured".
        #expect(report.objects?.structs == 3)
        #expect(report.objects?.classes == nil)
        #expect(report.swiftUIViews == nil)
    }

    @Test("bytes that are not JSON throw rather than decoding to an empty report")
    func notJSON() {
        // Given: sitrep's error text instead of its JSON (an argument it did not like).
        // When/Then: parsing surfaces the failure so the caller can degrade deliberately.
        #expect(throws: (any Error).self) {
            try SitrepReport.parse(Data("Error: unknown option".utf8))
        }
    }
}
