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
    /// After the leaderboards, which an activity is linked to.
    case activity

    /// The formats a leaderboard's scores may be shown in.
    private static let formatters = [
        "INTEGER", "DECIMAL_POINT_1_PLACE", "DECIMAL_POINT_2_PLACE", "DECIMAL_POINT_3_PLACE",
        "ELAPSED_TIME_CENTISECOND", "ELAPSED_TIME_SECOND", "ELAPSED_TIME_MINUTE",
        "MONEY_DOLLAR", "MONEY_DOLLAR_DECIMAL", "MONEY_EURO", "MONEY_EURO_DECIMAL",
        "MONEY_FRANC", "MONEY_FRANC_DECIMAL", "MONEY_KRONER", "MONEY_KRONER_DECIMAL",
        "MONEY_POUND", "MONEY_POUND_DECIMAL", "MONEY_YEN"
    ]

    /// The name of several.
    public var plural: String {
        switch self {
        case .achievement,
             .leaderboard:
            rawValue + "s"
        case .activity:
            "activities"
        }
    }

    /// The key of the entries under the file's `resources`.
    public var entriesKey: String {
        switch self {
        case .achievement,
             .leaderboard:
            plural
        case .activity:
            "gameActivities"
        }
    }

    /// The key of the localizations under the file's `resources`.
    public var localizationsKey: String {
        switch self {
        case .achievement,
             .leaderboard:
            rawValue + "Localizations"
        case .activity:
            "gameActivityLocalizations"
        }
    }

    /// The key of the pictures under the file's `resources`: one per localization, and for an activity one per
    /// entry.
    public var imagesKey: String {
        switch self {
        case .achievement,
             .leaderboard:
            rawValue + "Images"
        case .activity:
            "gameActivityDefaultImages"
        }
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
        case .activity:
            [
                "archived": .flag,
                "maximumPlayersCount": .number,
                "minimumPlayersCount": .number,
                "playStyle": .text,
                "properties": .properties,
                "referenceName": .text,
                "supportsPartyCode": .flag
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
        case .activity:
            ["referenceName"]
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
        case .activity:
            ["description": .text, "name": .text]
        }
    }

    /// The values App Store Connect takes for each attribute, of an entry or of a localization, that takes only
    /// some. A test holds them to the library's enumerations, which this module cannot see.
    public var choices: [String: [String]] {
        switch self {
        case .achievement:
            [:]
        case .leaderboard:
            [
                "defaultFormatter": Self.formatters,
                "formatterOverride": Self.formatters,
                "scoreSortType": ["ASC", "DESC"],
                "submissionType": ["BEST_SCORE", "MOST_RECENT_SCORE"],
                "visibility": ["SHOW_FOR_ALL", "HIDE_FOR_ALL"]
            ]
        case .activity:
            ["playStyle": ["ASYNCHRONOUS", "SYNCHRONOUS"]]
        }
    }

    /// The attributes App Store Connect refuses a new localization without, beside its locale.
    public var requiredLocalizationAttributes: Set<String> {
        switch self {
        case .achievement:
            ["afterEarnedDescription", "beforeEarnedDescription", "name"]
        case .leaderboard,
             .activity:
            ["name"]
        }
    }
}
