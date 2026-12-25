//
//  BuildStatusTable.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Fixed-width text table for `release status` — pure formatting (no ASC/network), so it's unit-testable
//  apart from the Bagbutik query that feeds it.
//

import Foundation

public enum BuildStatusTable {
    public static let columnHeaders = ["PLATFORM", "MARKETING", "BUILD", "STATE", "UPLOADED", "EXPIRED"]
    /// Width per column; the final column (EXPIRED) is left unpadded, so it has no entry here.
    public static let columnWidths = [10, 14, 14, 13, 21]

    /// The answer when App Store Connect lists no build for `appID` under the command's `filters`. An
    /// upload is listed only some minutes after it ends, so an empty answer is not yet a failed upload.
    public static func noBuildsMessage(appID: String, filters: String) -> String {
        """
        No builds found for app \(appID)\(filters).
          A build uploaded moments ago can take a few minutes to be listed: run `status` again before concluding.
        """
    }

    /// The header row.
    public static func header() -> String {
        row(columnHeaders)
    }

    /// Render one row; cells beyond ``columnWidths`` (the last column) are left unpadded.
    public static func row(_ cells: [String]) -> String {
        cells.enumerated()
            .map { index, cell in index < columnWidths.count ? cell.leftPadded(to: columnWidths[index]) : cell }
            .joined()
    }

    /// `YYYY-MM-DDTHH:MM` in UTC, or an em dash when absent.
    public static func formatDate(_ date: Date?) -> String {
        guard let date else {
            return "—"
        }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withFullDate, .withTime, .withColonSeparatorInTime]
        return formatter.string(from: date)
    }
}

extension String {
    /// Left-justify into a fixed-width column (truncating with a trailing space rather than overflowing).
    func leftPadded(to width: Int) -> String {
        if count >= width {
            return String(prefix(width - 1)) + " "
        }
        return self + String(repeating: " ", count: width - count)
    }
}
