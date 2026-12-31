//
//  GameCenterRequiredAttributesTests.swift
//  Armador · ArmadorCommandTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import BagbutikGameCenterModels
import Foundation
import Testing

/// The fields armador asks of a bundle are those the library's models of App Store Connect's interface
/// cannot be read without. Only the models are decoded; nothing is sent.
@Suite("The fields App Store Connect requires")
struct GameCenterRequiredAttributesTests {
    private static let values: [String: any Sendable] = [
        "vendorIdentifier": "com.example.game.entry", "locale": "en-GB", "name": "Name", "referenceName": "Reference",
        "points": 5, "repeatable": false, "showBeforeEarned": true, "afterEarnedDescription": "After",
        "beforeEarnedDescription": "Before", "defaultFormatter": "INTEGER", "scoreSortType": "DESC",
        "submissionType": "BEST_SCORE"
    ]

    private static func decodes(_ kind: GameCenterKind, localization: Bool, names: Set<String>) throws -> Bool {
        let data = try JSONSerialization.data(withJSONObject: values.filter { names.contains($0.key) })
        let type: any Decodable.Type = switch (kind, localization) {
        case (.achievement, false):
            GameCenterAchievementV2CreateRequest.Data.Attributes.self
        case (.achievement, true):
            GameCenterAchievementLocalizationV2CreateRequest.Data.Attributes.self
        case (.leaderboard, false):
            GameCenterLeaderboardV2CreateRequest.Data.Attributes.self
        case (.leaderboard, true):
            GameCenterLeaderboardLocalizationV2CreateRequest.Data.Attributes.self
        case (.activity, false):
            GameCenterActivityCreateRequest.Data.Attributes.self
        case (.activity, true):
            GameCenterActivityLocalizationCreateRequest.Data.Attributes.self
        }
        return (try? JSONDecoder().decode(type, from: data)) != nil
    }

    @Test("they are the ones armador names, no more and no fewer", arguments: GameCenterKind.allCases, [false, true])
    func required(kind: GameCenterKind, localization: Bool) throws {
        // Given: the names armador requires, with the one that keys the entry or the localization.
        let names = localization
            ? kind.requiredLocalizationAttributes.union(["locale"])
            : kind.requiredAttributes.union(["vendorIdentifier"])

        // When/Then: the model reads with exactly those, and with none of them left out.
        #expect(try Self.decodes(kind, localization: localization, names: names))
        for name in names {
            #expect(try !Self.decodes(kind, localization: localization, names: names.subtracting([name])), "\(name)")
        }
    }
}
