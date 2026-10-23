//
//  AXTreeTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("AXTree")
struct AXTreeTests {
    private let describeUI = Data("""
    [
      {
        "AXLabel": "Search",
        "AXFrame": "{{10, 20}, {100, 40}}",
        "children": [
          { "AXLabel": "Clear search", "AXFrame": "{{90, 30}, {20, 20}}" }
        ]
      },
      {
        "AXLabel": "",
        "AXFrame": "{{0, 0}, {10, 10}}",
        "AXChildren": [
          { "AXLabel": "Layers", "AXFrame": "{{300, 500}, {44, 44}}" }
        ]
      },
      { "AXLabel": "No frame here" }
    ]
    """.utf8)

    @Test("finds labelled elements at their tap centers, walking children and AXChildren")
    func walksTree() throws {
        // Given: a describe-ui tree nesting through both `children` and `AXChildren`.
        // When: matching every label.
        let matches = try AXTree.matches(inDescribeUIJSON: describeUI, labelContains: "")
        // Then: each labelled element with a frame is listed at its centre; the unlabelled and the
        // frameless ones are not.
        #expect(matches == [
            AXMatch(tapX: 60, tapY: 40, label: "Search", frame: "{{10, 20}, {100, 40}}"),
            AXMatch(tapX: 100, tapY: 40, label: "Clear search", frame: "{{90, 30}, {20, 20}}"),
            AXMatch(tapX: 322, tapY: 522, label: "Layers", frame: "{{300, 500}, {44, 44}}")
        ])
    }

    @Test("label filter is a case-insensitive substring")
    func filters() throws {
        // Given: the tree. When: filtering by an upper-case fragment.
        let matches = try AXTree.matches(inDescribeUIJSON: describeUI, labelContains: "SEARCH")
        // Then: both labels containing it, in any case, match.
        #expect(matches.map(\.label) == ["Search", "Clear search"])
    }

    @Test("invalid JSON throws; a valid tree with no matches returns empty")
    func invalidAndEmpty() throws {
        // Given/When: input that is not JSON, then a filter nothing matches.
        // Then: the first throws, the second returns no match.
        #expect(throws: AXTreeError.invalidJSON) {
            try AXTree.matches(inDescribeUIJSON: Data("not json".utf8), labelContains: "")
        }
        #expect(try AXTree.matches(inDescribeUIJSON: describeUI, labelContains: "nonexistent").isEmpty)
    }

    @Test("TSV row is tapX, tapY, label, frame")
    func tsv() {
        // Given: one match. When: rendering its row. Then: tab-separated, tap point first.
        let match = AXMatch(tapX: 60, tapY: 40, label: "Search", frame: "{{10, 20}, {100, 40}}")
        #expect(match.tsvRow == "60\t40\tSearch\t{{10, 20}, {100, 40}}")
    }
}
