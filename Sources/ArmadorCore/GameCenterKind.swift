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
        }
    }

    /// The pixel sizes Apple's Human Interface Guidelines give for the picture, at both scales, first those of
    /// iOS and macOS and then tvOS's: guidance, and no statement of what App Store Connect refuses.
    public var pictureSizes: [GameCenterPixelSize] {
        let shared = [GameCenterPixelSize(width: 1024, height: 1024), GameCenterPixelSize(width: 512, height: 512)]
        return switch self {
        case .achievement:
            shared + [GameCenterPixelSize(width: 640, height: 640), GameCenterPixelSize(width: 320, height: 320)]
        case .leaderboard:
            shared + [GameCenterPixelSize(width: 1318, height: 742), GameCenterPixelSize(width: 659, height: 371)]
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
