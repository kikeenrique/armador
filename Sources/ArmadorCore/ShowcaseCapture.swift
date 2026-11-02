//
//  ShowcaseCapture.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Where one `armador showcase <canvas>` run writes: one capture-run folder under
/// `documentation/design/current/`, laid out as that folder's README asks —
/// `<platform>/YYYY-MM-DD-<slug>/README.md` plus `screenshots/NN-state.png`.
public struct ShowcaseCapture: Equatable, Sendable {
    /// The design-captures folder, relative to the repository root.
    public static let capturesDirectory = "documentation/design/current"

    public let canvas: ShowcaseCanvas
    /// The run's day, `YYYY-MM-DD`.
    public let date: String

    /// `YYYY-MM-DD-showcase-<canvas>`.
    public var folderName: String {
        "\(date)-showcase-\(canvas.rawValue)"
    }

    /// The run folder relative to ``capturesDirectory`` — what the Capture Index links to.
    public var indexRelativeDirectory: String {
        "\(canvas.platformFolder)/\(folderName)"
    }

    /// The run folder relative to the repository root.
    public var directory: String {
        "\(Self.capturesDirectory)/\(indexRelativeDirectory)"
    }

    /// The screenshots folder relative to the repository root.
    public var screenshotsDirectory: String {
        "\(directory)/screenshots"
    }

    public init(canvas: ShowcaseCanvas, date: String) {
        self.canvas = canvas
        self.date = date
    }

    /// `date`'s day in `timeZone` as `YYYY-MM-DD`, the folder-name prefix. The default is the machine's
    /// own zone, so a run is filed under the day its owner made it.
    public static func dateStamp(_ date: Date, timeZone: TimeZone = .current) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        let year = parts.year ?? 0
        let month = parts.month ?? 0
        let day = parts.day ?? 0
        return "\(year)-\(month < 10 ? "0" : "")\(month)-\(day < 10 ? "0" : "")\(day)"
    }

    /// Whether `text` is a `YYYY-MM-DD` stamp — the shape `--date` accepts.
    public static func isDateStamp(_ text: String) -> Bool {
        text.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
    }
}
