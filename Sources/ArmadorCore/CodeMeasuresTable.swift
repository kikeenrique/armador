//
//  CodeMeasuresTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Renders ``CodeMeasures`` rows and appends them to the history document.
///
/// The append is idempotent and keyed by the commit cell, because CI re-runs and a second local
/// `--record` hand the same commit to the same document and must leave it byte-identical.
public enum CodeMeasuresTable {
    /// The column titles, in row order.
    public static let columns = [
        "Date",
        "Commit",
        "Files",
        "Lines",
        "Source",
        "Prod lines",
        "Test lines",
        "Tool lines",
        "Structs",
        "Classes",
        "Enums",
        "Protocols",
        "Extensions",
        "SwiftUI views",
        "Longest file",
        "Longest type"
    ]

    /// The table's title line — the anchor ``append(row:to:)`` finds the history by.
    public static var titleRow: String {
        "| \(columns.joined(separator: " | ")) |"
    }

    /// The two-line markdown header: the title row and the separator beneath it. No trailing newline.
    public static var header: String {
        let separator = "| \(columns.map { _ in "---" }.joined(separator: " | ")) |"
        return "\(titleRow)\n\(separator)"
    }

    /// One measurement as a markdown row. The file counts and the branch are only in `--json`, to
    /// keep the table narrow.
    public static func row(_ measures: CodeMeasures) -> String {
        let cells = [
            measures.date,
            measures.commit,
            cell(measures.scannedFiles),
            cell(measures.totalLines),
            cell(measures.sourceLines),
            String(measures.production.lines),
            String(measures.tests.lines),
            String(measures.tooling.lines),
            cell(measures.structs),
            cell(measures.classes),
            cell(measures.enums),
            cell(measures.protocols),
            cell(measures.extensions),
            cell(measures.swiftUIViews),
            measures.longestFile,
            measures.longestType
        ]
        return "| \(cells.joined(separator: " | ")) |"
    }

    /// Insert `row` into `document`, returning the whole document with exactly one trailing newline.
    ///
    /// - A row whose commit cell already appears in the history table leaves the document unchanged
    ///   (bar newline normalisation), so re-recording the same commit is a no-op.
    /// - When the history table is already present, the row goes immediately after its LAST line, so
    ///   the history reads oldest-first and any prose below it survives.
    /// - Otherwise the header and the row are appended after the existing prose.
    ///
    /// > Important: The table is found by this type's own header line, not by the last `|` in the
    /// > document, because the document holds other tables (a column legend) a row must not join.
    public static func append(row: String, to document: String) -> String {
        var lines = document.components(separatedBy: "\n")
        while let last = lines.last, last.isEmpty {
            lines.removeLast()
        }

        guard let headerIndex = lines.firstIndex(of: titleRow) else {
            if !lines.isEmpty {
                lines.append("")
            }
            lines.append(contentsOf: header.components(separatedBy: "\n"))
            lines.append(row)
            return lines.joined(separator: "\n") + "\n"
        }

        // The history is the unbroken run of table lines starting at the header.
        var lastTableLine = headerIndex
        while lines.index(after: lastTableLine) < lines.endIndex, lines[lines.index(after: lastTableLine)].hasPrefix("|") {
            lastTableLine = lines.index(after: lastTableLine)
        }
        let history = lines[headerIndex ... lastTableLine]
        if let commit = commitCell(of: row), history.contains(where: { commitCell(of: $0) == commit }) {
            return lines.joined(separator: "\n") + "\n"
        }
        lines.insert(row, at: lastTableLine + 1)
        return lines.joined(separator: "\n") + "\n"
    }

    /// The second cell of a markdown row — the commit the row is keyed by — or `nil` if the line is
    /// not a row with at least two cells.
    private static func commitCell(of line: String) -> String? {
        guard line.hasPrefix("|") else {
            return nil
        }
        let cells = line
            .split(separator: "|", omittingEmptySubsequences: false)
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .dropFirst()
            .dropLast()
        guard cells.count >= 2 else {
            return nil
        }
        return Array(cells)[1]
    }

    private static func cell(_ value: Int?) -> String {
        value.map(String.init) ?? "?"
    }
}
