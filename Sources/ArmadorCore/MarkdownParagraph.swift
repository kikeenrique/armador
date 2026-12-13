//
//  MarkdownParagraph.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The inline text of one paragraph, with the source line and column of every scalar.
struct MarkdownParagraph {
    var scalars: [Unicode.Scalar] = []
    var lineOf: [Int] = []
    /// 1-based column, in Unicode scalars, of each scalar in its source line.
    var columnOf: [Int] = []
    /// The marker indent when the paragraph opened a list item; `nil` for a plain paragraph.
    var listMarkerIndent: Int?

    var isEmpty: Bool {
        scalars.isEmpty
    }

    /// Appends `text`, a slice of `source` (the whole source line), so columns can be derived.
    mutating func append(_ text: Substring, line: Int, in source: Substring) {
        if !scalars.isEmpty {
            scalars.append("\n")
            lineOf.append(line)
            columnOf.append(0)
        }
        var column = source.unicodeScalars.distance(from: source.startIndex, to: text.startIndex) + 1
        for scalar in text.unicodeScalars {
            scalars.append(scalar)
            lineOf.append(line)
            columnOf.append(column)
            column += 1
        }
    }
}
