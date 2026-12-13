//
//  AXTreeTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("AXTree")
struct AXTreeTests {
    /// A trimmed `manzanero tree --compact` document: two labelled nodes, an unlabelled one, a labelled
    /// one with a fractional frame and one without a frame.
    private let tree = Data("""
    {
      "application": {"pid": 1, "selection": "frontmost-or-centre-hit"},
      "nodeCount": 5,
      "nodes": [
        {"frame":[10,20,100,40],"handle":"ax:1:a","id":"n0","label":"Search","visible":true},
        {"frame":[90,30,20,20],"handle":"ax:1:b","id":"n1","label":"Clear search","parentId":"n0","visible":true},
        {"frame":[0,0,10,10],"handle":"ax:1:c","id":"n2","visible":true},
        {"frame":[300.5,500,44,44],"handle":"ax:1:d","id":"n3","label":"Layers","parentId":"n2","visible":true},
        {"handle":"ax:1:e","id":"n4","label":"No frame here","visible":true}
      ],
      "screen": {"interfaceHeightPoints": 874, "interfaceWidthPoints": 402},
      "view": "compact"
    }
    """.utf8)

    @Test("finds labelled elements at their centres, in the tree's order")
    func listsLabelledNodes() throws {
        // Given: the compact tree.
        // When: matching every label.
        let matches = try AXTree.matches(inTreeJSON: tree, labelContains: "")
        // Then: each labelled node with a frame is listed at its centre; the unlabelled and the
        // frameless ones are not, and a fractional frame keeps its fraction.
        #expect(matches == [
            AXMatch(tapX: 60, tapY: 40, label: "Search", frame: "[10, 20, 100, 40]"),
            AXMatch(tapX: 100, tapY: 40, label: "Clear search", frame: "[90, 30, 20, 20]"),
            AXMatch(tapX: 323, tapY: 522, label: "Layers", frame: "[300.5, 500, 44, 44]")
        ])
    }

    @Test("label filter is a case-insensitive substring")
    func filters() throws {
        // Given: the tree. When: filtering by an upper-case fragment.
        let matches = try AXTree.matches(inTreeJSON: tree, labelContains: "SEARCH")
        // Then: both labels containing it, in any case, match.
        #expect(matches.map(\.label) == ["Search", "Clear search"])
    }

    @Test("invalid JSON throws; a valid tree with no matches or no nodes returns empty")
    func invalidAndEmpty() throws {
        // Given/When: input that is not JSON, a filter nothing matches, and a tree with no nodes.
        // Then: the first throws, the others return no match.
        #expect(throws: AXTreeError.invalidJSON) {
            try AXTree.matches(inTreeJSON: Data("not json".utf8), labelContains: "")
        }
        #expect(try AXTree.matches(inTreeJSON: tree, labelContains: "nonexistent").isEmpty)
        #expect(try AXTree.matches(inTreeJSON: Data(#"{"nodeCount":0}"#.utf8), labelContains: "").isEmpty)
    }

    @Test("TSV row is centre x, centre y, label, frame")
    func tsv() {
        // Given: one match. When: rendering its row. Then: tab-separated, centre first.
        let match = AXMatch(tapX: 60, tapY: 40, label: "Search", frame: "[10, 20, 100, 40]")
        #expect(match.tsvRow == "60\t40\tSearch\t[10, 20, 100, 40]")
    }
}
