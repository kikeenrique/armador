//
//  GameCenterReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The lines `armador game-center` prints for a comparison: the counts, then the details by entry.
public enum GameCenterReport {
    /// The summary: one line per kind of thing compared with the count of each state, then what needs
    /// attention.
    public static func summary(_ comparison: GameCenterComparison) -> [String] {
        var lines: [String] = []
        if !comparison.isEnabled {
            lines.append("Game Center is not enabled for the app in App Store Connect: enabling it would be the first "
                + "write, and everything in the file is new.")
        }
        for kind in GameCenterKind.allCases {
            lines.append(row(kind.plural, comparison.entries.filter { $0.kind == kind }.map(\.difference)))
        }
        let localizations = comparison.entries.flatMap(\.localizations)
        lines.append(row("localizations", localizations.map(\.difference)))
        lines.append(row("pictures", localizations.compactMap(\.picture)))
        lines += comparison.problems.map { "✗ \($0)" }
        lines += comparison.notes.map { "note: \($0)" }
        return lines
    }

    /// The details, each change written from App Store Connect's value to the file's. Without `verbose`,
    /// only what is not unchanged, and a new entry in one line; with it, also every value a new entry and a new
    /// localization would be written with.
    public static func details(_ comparison: GameCenterComparison, verbose: Bool = false) -> [String] {
        comparison.entries.filter { verbose || !$0.isUnchanged }.flatMap { entry in
            [heading(entry)]
                + entry.changes.map { "    \($0)" }
                + (verbose && entry.difference == .new ? values(entry.file?.writtenAttributes ?? [:], indent: 4) : [])
                + entry.localizations
                .filter { verbose || (entry.difference != .new && !$0.isUnchanged) }
                .flatMap { [line($0)] + (verbose ? newValues($0) : []) }
        }
    }

    /// The last line: what the comparison cost, and that it changed nothing.
    public static func closing(requests: Int) -> String {
        "\(requests) GET request\(requests == 1 ? "" : "s") sent to App Store Connect; nothing was written."
    }

    private static func row(_ title: String, _ differences: [GameCenterDifference]) -> String {
        let counts = GameCenterDifference.allCases.compactMap { difference in
            let count = differences.count { $0 == difference }
            return count == 0 ? nil : "\(count) \(difference.label)"
        }
        let padding = String(repeating: " ", count: max(1, 15 - title.count))
        return title + padding + (counts.isEmpty ? "none" : counts.joined(separator: ", "))
    }

    private static func heading(_ entry: GameCenterEntryComparison) -> String {
        var states = [entry.difference == .unchanged ? "attributes unchanged" : entry.difference.label]
        if entry.difference == .new {
            states.append("\(entry.localizations.count) localization(s)")
            states.append("\(entry.localizations.count { $0.picture == .new }) picture(s)")
        }
        if let version = entry.version {
            states.append("version \(version.number)" + (version.state.map { " \($0)" } ?? ""))
        }
        return "\(entry.difference.sign) \(entry.kind.rawValue) \(entry.vendorIdentifier): "
            + states.joined(separator: ", ")
    }

    /// What a localization would be written with: its texts when it is new, and the picture when that is.
    private static func newValues(_ localization: GameCenterLocalizationComparison) -> [String] {
        var lines = localization.difference == .new ? values(localization.file?.writtenAttributes ?? [:], indent: 8) : []
        if localization.picture == .new, let picture = localization.file?.picture, let path = picture.path {
            lines.append("        picture: \(path)" + (picture.pixelSize.map { ", \($0) pixels" } ?? ""))
        }
        return lines
    }

    private static func values(_ attributes: [String: GameCenterValue], indent: Int) -> [String] {
        attributes.sorted { $0.key < $1.key }.map { key, value in
            String(repeating: " ", count: indent) + "\(key): \(value.shown)"
        }
    }

    private static func line(_ localization: GameCenterLocalizationComparison) -> String {
        var parts = [localization.difference.label] + localization.changes
        if let picture = localization.picture {
            // Equal sizes are all that is known of an unchanged picture.
            let state = picture == .unchanged ? "same size, content not compared" : picture.label
            parts.append("picture \(state)" + (localization.pictureChange.map { " (\($0))" } ?? ""))
        }
        if let problem = localization.pictureProblem {
            parts.append("✗ picture \(problem) in App Store Connect")
        }
        return "    \(localization.difference.sign) \(localization.locale): " + parts.joined(separator: "; ")
    }
}
