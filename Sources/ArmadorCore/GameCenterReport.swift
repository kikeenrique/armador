//
//  GameCenterReport.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The lines `armador game-center` prints for a comparison: the counts, then the details by entry.
public enum GameCenterReport {
    /// What a bundle holds, in counts, each named as one or as several; the activities only when there is one.
    public static func contents(of bundle: GameCenterBundle) -> String {
        let counts = GameCenterKind.allCases.map { kind in (kind, bundle.entries.count { $0.kind == kind }) }
        let localizations = bundle.entries.map(\.localizations.count).reduce(0, +)
        let shown = counts.filter { kind, count in kind != .activity || count > 0 }
            .map { kind, count in "\(count) \(count == 1 ? kind.rawValue : kind.plural)" }
        return (shown + ["\(localizations) \(localizations == 1 ? "localization" : "localizations")"])
            .joined(separator: ", ")
    }

    /// The summary: one line per kind of thing compared with the count of each state, then what needs
    /// attention.
    public static func summary(_ comparison: GameCenterComparison) -> [String] {
        var lines: [String] = []
        if !comparison.isEnabled {
            lines.append("Game Center is not enabled for the app in App Store Connect: enabling it would be the first "
                + "write, and everything in the file is new.")
        }
        for kind in GameCenterKind.allCases {
            let differences = comparison.entries.filter { $0.kind == kind }.map(\.difference)
            // Most apps have no activity, and nothing was asked about any for a file without one.
            if kind != .activity || !differences.isEmpty {
                lines.append(row(kind.plural, differences))
            }
        }
        let localizations = comparison.entries.flatMap(\.localizations)
        lines.append(row("localizations", localizations.map(\.difference)))
        lines.append(row("pictures",
                         localizations.compactMap(\.picture) + comparison.entries.compactMap(\.picture.difference)))
        let links = comparison.entries.flatMap(\.links)
        if !links.isEmpty {
            lines.append(row("links", links.map(\.difference)))
        }
        lines += comparison.problems.map { "✗ \($0)" }
        lines += comparison.notes.map { "note: \($0)" }
        return lines
    }

    /// The details, each change written from App Store Connect's value to the file's. Without `verbose`,
    /// only what is not unchanged, and a new entry in one line; with it, also every value a new entry and a new
    /// localization would be written with.
    public static func details(_ comparison: GameCenterComparison, verbose: Bool = false) -> [String] {
        comparison.entries.filter { verbose || !$0.isUnchanged }.flatMap { entry in
            var lines = [heading(entry)] + entry.changes.map { "    \($0)" }
            if verbose, entry.difference == .new {
                lines += values(entry.file?.writtenAttributes ?? [:], indent: 4)
            }
            for localization in entry.localizations
                where verbose || (entry.difference != .new && !localization.isUnchanged) {
                lines.append(line(localization))
                lines += verbose ? newValues(localization) : []
            }
            lines += defaultPicture(of: entry, verbose: verbose)
            for link in entry.links where verbose || (entry.difference != .new && link.difference != .unchanged) {
                lines.append(line(link))
            }
            return lines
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
            let pictures = entry.localizations.count { $0.picture == .new } + (entry.picture.difference == .new ? 1 : 0)
            states.append("\(pictures) picture(s)")

            if !entry.links.isEmpty {
                states.append("\(entry.links.count) link(s)")
            }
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
        if localization.picture == .new, let picture = localization.file?.picture {
            lines += file(of: picture)
        }
        return lines
    }

    /// The default picture of an activity; with `verbose` also its file, whose pixels armador does not judge.
    private static func defaultPicture(of entry: GameCenterEntryComparison, verbose: Bool) -> [String] {
        guard let difference = entry.picture.difference,
              verbose || (entry.difference != .new && !entry.picture.isUnchanged) else {
            return []
        }
        return ["    \(difference.sign) default " + words(for: entry.picture).joined(separator: "; ")]
            + (verbose ? entry.picture.file.map(file) ?? [] : [])
    }

    private static func file(of picture: GameCenterPicture) -> [String] {
        picture.path.map { ["        picture: \($0)" + (picture.pixelSize.map { ", \($0) pixels" } ?? "")] } ?? []
    }

    private static func line(_ link: GameCenterLinkComparison) -> String {
        "    \(link.difference.sign) link to leaderboard \(link.leaderboard): "
            + (link.difference == .notCompared ? "App Store Connect gave only some links" : link.difference.label)
            + (link.otherActivity.map { "; it is linked to activity \($0) in App Store Connect" } ?? "")
    }

    private static func values(_ attributes: [String: GameCenterValue], indent: Int) -> [String] {
        attributes.sorted { $0.key < $1.key }.map { key, value in
            String(repeating: " ", count: indent) + "\(key): \(value.shown)"
        }
    }

    private static func line(_ localization: GameCenterLocalizationComparison) -> String {
        let parts = [localization.difference.label] + localization.changes + words(for: localization.pictures)
        return "    \(localization.difference.sign) \(localization.locale): " + parts.joined(separator: "; ")
    }

    private static func words(for picture: GameCenterPictureComparison) -> [String] {
        var parts: [String] = []
        if let difference = picture.difference {
            // Equal sizes are all that is known of an unchanged picture.
            let state = difference == .unchanged ? "same size, content not compared" : difference.label
            parts.append("picture \(state)" + (picture.change.map { " (\($0))" } ?? ""))
        }
        if let problem = picture.problem {
            parts.append("✗ picture \(problem) in App Store Connect")
        }
        return parts
    }
}
