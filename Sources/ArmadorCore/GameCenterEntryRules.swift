//
//  GameCenterEntryRules.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The limits and rules Apple's pages state for Game Center entries, beside the shape of their attributes;
/// specs/testflight-delivery.md § Game Center resources names the page of each.
enum GameCenterEntryRules {
    /// The longest vendor identifier. Apple counts characters and "assumes single-byte characters", so it is
    /// measured in bytes.
    static let maximumIdentifierLength = 100

    private static let recurrence = ["recurrenceDuration", "recurrenceRule", "recurrenceStartDate"]

    /// What App Store Connect does not take of an entry.
    static func problems(of entry: GameCenterEntry) -> [String] {
        var problems: [String] = []
        let length = entry.vendorIdentifier.utf8.count
        if length > maximumIdentifierLength {
            problems.append("vendorIdentifier is \(length) bytes long, over the limit of \(maximumIdentifierLength) "
                + "single-byte characters")
        }
        let start = value("scoreRangeStart", of: entry)
        let end = value("scoreRangeEnd", of: entry)
        switch (start, end) {
        case let (start?, nil):
            problems
                .append("scoreRangeStart is \(start.shown) and scoreRangeEnd is missing: App Store Connect takes both or neither")
        case let (nil, end?):
            problems
                .append("scoreRangeEnd is \(end.shown) and scoreRangeStart is missing: App Store Connect takes both or neither")
        case let (start?, end?) where start == end:
            problems.append("scoreRangeStart and scoreRangeEnd are both \(start.shown): App Store Connect takes two that differ")
        case (.some, .some),
             (nil, nil):
            break
        }
        let missing = recurrence.filter { value($0, of: entry) == nil }
        if !missing.isEmpty, missing.count < recurrence.count {
            problems.append("it recurs and \(missing.joined(separator: ", ")) is missing: a recurring leaderboard takes "
                + "recurrenceDuration, recurrenceRule and recurrenceStartDate together")
        }
        return problems
    }

    /// What looks wrong in an entry and no page says is refused.
    static func notes(of entry: GameCenterEntry) -> [String] {
        guard case let .number(start)? = value("scoreRangeStart", of: entry),
              case let .number(end)? = value("scoreRangeEnd", of: entry), start > end else {
            return []
        }
        return ["scoreRangeStart \(start) is over scoreRangeEnd \(end); no page found says whether App Store Connect takes that"]
    }

    /// The line for more entries of `kind` than an app may have, archived ones included; nil within the limit.
    static func countProblem(_ count: Int, of kind: GameCenterKind) -> String? {
        let limit: Int? = switch kind {
        case .achievement:
            100
        case .leaderboard:
            // With leaderboard sets, which may be in App Store Connect and never in the file.
            500
        case .activity:
            // No page read gives one.
            nil
        }
        return limit.flatMap { limit in
            count > limit ? "\(kind.plural): \(count) in the file, over the limit of \(limit) for an app" : nil
        }
    }

    /// The line for a number of entries that only some apps may have; nil for one any app may.
    static func countNote(_ count: Int, of kind: GameCenterKind) -> String? {
        guard kind == .leaderboard, count > 100, countProblem(count, of: kind) == nil else {
            return nil
        }
        return "\(kind.plural): \(count) in the file; App Store Connect takes more than 100 only for an app with leaderboard sets"
    }

    /// The line for a locale Apple's table does not hold; nil for one it does.
    static func localeProblem(_ locale: String) -> String? {
        GameCenterLocales.all.contains(locale)
            ? nil
            : "the locale \(locale) is not in Apple's table of locale shortcodes (App Store Connect API, \"Managing metadata in "
            + "your app by using locale shortcodes\")"
    }

    /// An attribute that holds something; nil for one that is empty or absent, as every one of another kind is.
    private static func value(_ key: String, of entry: GameCenterEntry) -> GameCenterValue? {
        entry.attributes[key].flatMap { $0.isEmpty ? nil : $0 }
    }
}
