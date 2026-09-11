//
//  CodeMeasuresTable.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The markdown half of `armador measures`: one ``CodeMeasures`` rendered as a table row, and a PURE
//  append that decides where that row goes in an existing document.
//
//  The append is idempotent and keyed by the COMMIT cell, because the recording caller is CI: a
//  workflow re-dispatch, a re-run of a failed job, or a second local `--record` all hand the same
//  commit to the same document, and every one of them must leave it byte-identical. That is also why
//  the caller can compare the returned string with what it read and skip the write entirely.
//
//  No file I/O lives here — the command reads and writes, this decides.
//

import Foundation

/// Renders ``CodeMeasures`` rows and appends them to the history document.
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

    /// One measurement as a markdown row. Per-category file counts and the branch are deliberately
    /// absent — they live in `--json`, and the table is already sixteen columns wide.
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
    /// > Important: the table is found by matching this type's own header line, **not** by looking for
    /// > the last `|` in the document. The doc around the history is prose with tables of its own (a
    /// > column legend, for one), and anchoring on "the last table line" appended the first ever row
    /// > to the legend instead — measured, not hypothetical.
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
