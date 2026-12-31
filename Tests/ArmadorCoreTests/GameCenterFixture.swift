//
//  GameCenterFixture.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
@testable import ArmadorCore

/// A small invented resources file: two achievements and a leaderboard, in two languages that share one
/// picture file per entry.
enum GameCenterFixture {
    static let first = "com.example.game.achievement.first"
    static let second = "com.example.game.achievement.second"
    static let board = "com.example.game.leaderboard.best"

    /// The size of each picture file in the bundle.
    static let pictures = ["en-GB/first.png": 100, "en-GB/second.png": 200, "en-GB/best.png": 300]

    static let json = """
    {
      "meta" : { "version" : "2024-11-15" },
      "resources" : {
        "achievementImages" : {
          "\(first)-en-GB" : [ { "localID" : "a", "url" : "en-GB\\/first.png" } ],
          "\(first)-es-ES" : [ { "localID" : "b", "url" : "en-GB\\/first.png" } ],
          "\(second)-en-GB" : [ { "localID" : "c", "url" : "en-GB\\/second.png" } ]
        },
        "achievementLocalizations" : {
          "\(first)" : [
            { "afterEarnedDescription" : "Won a game", "beforeEarnedDescription" : "Win a game",
              "locale" : "en-GB", "localID" : "a", "name" : "First win" },
            { "afterEarnedDescription" : "Ganaste una partida", "beforeEarnedDescription" : "Gana una partida",
              "locale" : "es-ES", "localID" : "b", "name" : "Primera victoria" }
          ],
          "\(second)" : [
            { "afterEarnedDescription" : "Won two games", "beforeEarnedDescription" : "Win two games",
              "locale" : "en-GB", "localID" : "c", "name" : "Second win" }
          ]
        },
        "achievements" : [
          { "activityProperties" : { }, "archived" : false, "points" : 5, "referenceName" : "First",
            "repeatable" : false, "showBeforeEarned" : true, "vendorIdentifier" : "\(first)" },
          { "activityProperties" : { }, "archived" : false, "points" : 10, "referenceName" : "Second",
            "repeatable" : false, "showBeforeEarned" : true, "vendorIdentifier" : "\(second)" }
        ],
        "leaderboardImages" : { "\(board)-en-GB" : [ { "localID" : "d", "url" : "en-GB\\/best.png" } ] },
        "leaderboardLocalizations" : {
          "\(board)" : [
            { "description" : "The best score", "formatterOverride" : "INTEGER", "formatterSuffix" : "points",
              "formatterSuffixSingular" : "point", "locale" : "en-GB", "localID" : "d", "name" : "Best" }
          ]
        },
        "leaderboards" : [
          { "activityProperties" : { }, "archived" : false, "defaultFormatter" : "INTEGER",
            "referenceName" : "Best", "scoreRangeEnd" : null, "scoreRangeStart" : null,
            "scoreSortType" : "DESC", "submissionType" : "BEST_SCORE", "vendorIdentifier" : "\(board)",
            "visibility" : "SHOW_FOR_ALL" }
        ]
      }
    }
    """

    /// The bytes of the picture at `path`; nil when the fixture has none there.
    static func picture(_ path: String) -> Data? {
        pictures[path].map { png(width: 1024, height: 1024, count: $0) }
    }

    /// A PNG of that many pixels as far as its header, then zeros up to `count` bytes.
    static func png(width: Int, height: Int, count: Int = 100) -> Data {
        var data = Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 0, 0, 0, 13] + Array("IHDR".utf8))
        for side in [width, height] {
            data.append(contentsOf: [24, 16, 8, 0].map { UInt8(truncatingIfNeeded: side >> $0) })
        }
        data.append(Data(count: max(0, count - data.count)))
        return data
    }

    /// The fixture's bundle, with each text of `changes` replaced by its value first and its pictures read with
    /// `picture`.
    static func bundle(_ changes: [String: String] = [:],
                       picture: @escaping (String) -> Data? = picture) throws -> GameCenterBundle {
        var text = json
        for (old, new) in changes {
            precondition(text.contains(old), "the fixture does not hold \(old)")
            text = text.replacingOccurrences(of: old, with: new)
        }
        return try GameCenterBundleParser.parse(Data(text.utf8), pictureData: picture)
    }

    /// The problems the fixture has after `changes`; none when it is still valid.
    static func problems(_ changes: [String: String] = [:],
                         picture: @escaping (String) -> Data? = picture) throws -> [String] {
        do {
            _ = try bundle(changes, picture: picture)
            return []
        } catch let error as GameCenterBundleError {
            return error.problems
        }
    }

    /// App Store Connect holding exactly the fixture, each entry in a live first version and every picture
    /// processed.
    static func remoteEntries() throws -> [GameCenterEntry] {
        try bundle().entries.map { entry in
            GameCenterEntry(kind: entry.kind,
                            vendorIdentifier: entry.vendorIdentifier,
                            attributes: entry.attributes,
                            localizations: entry.localizations.map { localization in
                                GameCenterLocalization(locale: localization.locale,
                                                       attributes: localization.attributes,
                                                       picture: GameCenterPicture(fileSize: localization.picture?.fileSize,
                                                                                  deliveryState: "COMPLETE"))
                            },
                            version: GameCenterEntryVersion(id: "version-\(entry.vendorIdentifier)", number: 1, state: "LIVE"))
        }
    }
}
