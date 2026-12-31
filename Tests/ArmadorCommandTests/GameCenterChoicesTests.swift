//
//  GameCenterChoicesTests.swift
//  Armador · ArmadorCommandTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import BagbutikGameCenterModels
import Testing

/// The values armador lets through in a bundle are those the library's models of App Store Connect's interface
/// can hold, since `--apply` writes with them.
@Suite("The values App Store Connect takes")
struct GameCenterChoicesTests {
    @Test("they are the ones armador names, no more and no fewer")
    func choices() {
        // Given: the library's enumerations, by the attribute that takes one.
        let formatters = GameCenterLeaderboardFormatter.allCases.map(\.rawValue)
        let library = [
            "defaultFormatter": formatters,
            "formatterOverride": formatters,
            "scoreSortType": GameCenterLeaderboardV2.Attributes.ScoreSortType.allCases.map(\.rawValue),
            "submissionType": GameCenterLeaderboardV2.Attributes.SubmissionType.allCases.map(\.rawValue),
            "visibility": GameCenterLeaderboardV2.Attributes.Visibility.allCases.map(\.rawValue)
        ]

        // When/Then: armador's are the same, and an achievement has none.
        #expect(GameCenterKind.leaderboard.choices.mapValues { $0.sorted() } == library.mapValues { $0.sorted() })
        #expect(GameCenterKind.achievement.choices.isEmpty)

        // And: so is an activity's one.
        let styles = GameCenterActivity.Attributes.PlayStyle.allCases.map(\.rawValue)
        #expect(GameCenterKind.activity.choices.mapValues { $0.sorted() } == ["playStyle": styles.sorted()])
    }
}
