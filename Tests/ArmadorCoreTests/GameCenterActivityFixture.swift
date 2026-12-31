//
//  GameCenterActivityFixture.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
@testable import ArmadorCore

/// ``GameCenterFixture`` with a second leaderboard and one activity linked to both leaderboards, in the shape
/// Xcode's editor writes.
enum GameCenterActivityFixture {
    static let play = "com.example.game.activity.play"
    static let other = "com.example.game.leaderboard.other"
    /// The activity's default picture, at the bundle's root.
    static let picturePath = "GameActivityImage-\(play).png"
    /// The size of that file.
    static let pictureSize = 400
    /// The value of the list that links the activity.
    static let links = "[ \"Leaderboard\", { \"\(play)\" : [ \"\(GameCenterFixture.board)\", \"\(other)\" ] } ]"

    /// The size of every picture file of the bundle.
    static let pictures = GameCenterFixture.pictures.merging([picturePath: pictureSize]) { $1 }

    static let json = replacing([
        ("\"resources\" : {", """
        "resources" : {
            "gameActivities" : [
              { "archived" : false, "maximumPlayersCount" : null, "minimumPlayersCount" : null, "playStyle" : null,
                "properties" : { }, "referenceName" : "Play", "supportsPartyCode" : false,
                "vendorIdentifier" : "\(play)" }
            ],
            "gameActivityAssociatedResources" : \(links),
            "gameActivityDefaultImages" : { "\(play)" : { "localID" : "\(play)", "url" : "\(picturePath)" } },
            "gameActivityLocalizations" : {
              "\(play)" : [
                { "description" : "Play a level", "locale" : "en-GB", "localID" : "\(play)-en-GB", "name" : "Play" }
              ]
            },
        """),
        ("\"leaderboardLocalizations\" : {", """
        "leaderboardLocalizations" : {
              "\(other)" : [ { "locale" : "en-GB", "localID" : "e", "name" : "Other" } ],
        """),
        ("\"leaderboards\" : [", """
        "leaderboards" : [
              { "activityProperties" : { "mode" : "level" }, "archived" : false, "defaultFormatter" : "INTEGER",
                "referenceName" : "Other", "scoreSortType" : "DESC", "submissionType" : "BEST_SCORE",
                "vendorIdentifier" : "\(other)" },
        """)
    ], in: GameCenterFixture.json)

    /// The bytes of the picture at `path`, the activity's in the pixels of an artwork; nil when there is none.
    static func picture(_ path: String) -> Data? {
        path == picturePath
            ? GameCenterFixture.png(width: 3840, height: 2160, count: pictureSize)
            : GameCenterFixture.picture(path)
    }

    /// The fixture's bundle, each text of `changes` replaced in turn.
    static func bundle(_ changes: [(old: String, new: String)] = [],
                       picture: @escaping (String) -> Data? = picture) throws -> GameCenterBundle {
        try GameCenterBundleParser.parse(Data(replacing(changes, in: json).utf8), pictureData: picture)
    }

    /// The problems the fixture has after `changes`; none when it is still valid.
    static func problems(_ changes: [(old: String, new: String)] = [],
                         picture: @escaping (String) -> Data? = picture) throws -> [String] {
        do {
            _ = try bundle(changes, picture: picture)
            return []
        } catch let error as GameCenterBundleError {
            return error.problems
        }
    }

    static func replacing(_ changes: [(old: String, new: String)], in text: String) -> String {
        changes.reduce(into: text) { text, change in
            precondition(text.contains(change.old), "the fixture does not hold \(change.old)")
            text = text.replacingOccurrences(of: change.old, with: change.new)
        }
    }
}
