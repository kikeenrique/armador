//
//  ShowcaseCapture.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where one `armador showcase <canvas>` run writes: the canvas's one folder under
/// `documentation/design/current/` — `<platform>/showcase-<canvas>/README.md` plus
/// `screenshots/NN-state.png` — which every run that exports (``ShowcaseExportDecision``) overwrites, so
/// the folder shows the app as the last such run saw it and git history keeps the earlier runs.
public struct ShowcaseCapture: Equatable, Sendable {
    /// The design-captures folder, relative to the repository root.
    public static let capturesDirectory = "documentation/design/current"

    public let canvas: ShowcaseCanvas
    /// The run's day, `YYYY-MM-DD` — shown in the README title and the Capture Index row, never in the
    /// folder name.
    public let date: String

    /// `showcase-<canvas>`: undated, so a re-run lands in the same folder.
    public var folderName: String {
        "showcase-\(canvas.rawValue)"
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

    /// `date`'s day in `timeZone` as `YYYY-MM-DD`, the run's day. The default is the machine's own zone,
    /// so a run is dated the day its owner made it.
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
