//
//  ShowcaseCaptureIndex.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The Capture Index table in `documentation/design/current/README.md`, kept current by
/// `armador showcase`: one row per canvas, refreshed in place on every run — the canvas's folder is
/// fixed, so its row carries the latest run's day and count.
public enum ShowcaseCaptureIndex {
    /// The heading the table sits under.
    static let heading = "## Capture Index"

    /// The index row for one run.
    public static func row(for capture: ShowcaseCapture, screenshotCount: Int, device: String) -> String {
        let link = "[Showcase: \(capture.canvas.title)](\(capture.indexRelativeDirectory)/README.md)"
        let notes = "`mise run showcase \(capture.canvas.rawValue)` on \(device); artifacts, not assertions."
        return "| \(capture.canvas.platformTitle) | \(capture.date) | \(link) | \(screenshotCount) | \(notes) |"
    }

    /// `readme` with `row` in the Capture Index table: replacing the row that links the same canvas folder,
    /// else appended after the table's last row. Nil when the page has no such table.
    public static func upsert(row: String, for capture: ShowcaseCapture, in readme: String) -> String? {
        var lines = readme.components(separatedBy: "\n")
        guard let headingIndex = lines.firstIndex(of: heading) else {
            return nil
        }
        // The table: the first run of `|` lines after the heading.
        guard let tableStart = lines[(headingIndex + 1)...].firstIndex(where: { $0.hasPrefix("|") }) else {
            return nil
        }
        var tableEnd = tableStart
        while tableEnd + 1 < lines.count, lines[tableEnd + 1].hasPrefix("|") {
            tableEnd += 1
        }
        // The header and the delimiter row are the first two lines; a data row is never matched there.
        let link = "(\(capture.indexRelativeDirectory)/README.md)"
        if let existing = lines[tableStart ... tableEnd].firstIndex(where: { $0.contains(link) }), existing > tableStart + 1 {
            lines[existing] = row
        } else {
            lines.insert(row, at: tableEnd + 1)
        }
        return lines.joined(separator: "\n")
    }
}
