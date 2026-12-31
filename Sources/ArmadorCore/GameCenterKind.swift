//
//  GameCenterKind.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The kinds of Game Center entry `armador game-center` compares, with what Apple's interface calls their
/// attributes.
public enum GameCenterKind: String, CaseIterable, Sendable {
    case achievement
    case leaderboard

    /// The name of several.
    public var plural: String {
        rawValue + "s"
    }

    /// The key of the entries under the file's `resources`.
    public var entriesKey: String {
        plural
    }

    /// The key of the localizations under the file's `resources`.
    public var localizationsKey: String {
        rawValue + "Localizations"
    }

    /// The key of the pictures under the file's `resources`.
    public var imagesKey: String {
        rawValue + "Images"
    }

    /// Every attribute of an entry that is compared, with the shape of its value.
    public var attributes: [String: GameCenterValue.Shape] {
        switch self {
        case .achievement:
            [
                "activityProperties": .properties,
                "archived": .flag,
                "points": .number,
                "referenceName": .text,
                "repeatable": .flag,
                "showBeforeEarned": .flag
            ]
        case .leaderboard:
            [
                "activityProperties": .properties,
                "archived": .flag,
                "defaultFormatter": .text,
                "recurrenceDuration": .text,
                "recurrenceRule": .text,
                "recurrenceStartDate": .date,
                "referenceName": .text,
                "scoreRangeEnd": .number,
                "scoreRangeStart": .number,
                "scoreSortType": .text,
                "submissionType": .text,
                "visibility": .text
            ]
        }
    }

    /// The attributes App Store Connect refuses a new entry without, beside its vendor identifier.
    public var requiredAttributes: Set<String> {
        switch self {
        case .achievement:
            ["points", "referenceName", "repeatable", "showBeforeEarned"]
        case .leaderboard:
            ["defaultFormatter", "referenceName", "scoreSortType", "submissionType"]
        }
    }

    /// Every attribute of a localization that is compared, beside its locale.
    public var localizationAttributes: [String: GameCenterValue.Shape] {
        switch self {
        case .achievement:
            ["afterEarnedDescription": .text, "beforeEarnedDescription": .text, "name": .text]
        case .leaderboard:
            [
                "description": .text,
                "formatterOverride": .text,
                "formatterSuffix": .text,
                "formatterSuffixSingular": .text,
                "name": .text
            ]
        }
    }

    /// The attributes App Store Connect refuses a new localization without, beside its locale.
    public var requiredLocalizationAttributes: Set<String> {
        switch self {
        case .achievement:
            ["afterEarnedDescription", "beforeEarnedDescription", "name"]
        case .leaderboard:
            ["name"]
        }
    }
}
