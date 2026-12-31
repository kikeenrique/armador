//
//  GameCenterBundleTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("The Game Center resources file")
struct GameCenterBundleTests {
    private typealias Fixture = GameCenterFixture

    @Test("a complete file is read whole, one picture file serving several languages")
    func completeFile() throws {
        // Given/When: the fixture.
        let bundle = try Fixture.bundle()

        // Then: its entries in order, with their values, languages and pictures.
        #expect(bundle.entries.map(\.vendorIdentifier) == [Fixture.first, Fixture.second, Fixture.board])
        #expect(bundle.entries.map(\.kind) == [.achievement, .achievement, .leaderboard])
        let first = bundle.entries[0]
        #expect(first.attributes["points"] == .number(5))
        #expect(first.attributes["showBeforeEarned"] == .flag(true))
        #expect(first.localizations.map(\.locale) == ["en-GB", "es-ES"])
        #expect(first.localizations.map(\.picture?.fileSize) == [100, 100])
        #expect(first.localizations[1].attributes["name"] == .text("Primera victoria"))
        #expect(bundle.entries[2].attributes["scoreRangeEnd"] == GameCenterValue.none)
        #expect(bundle.notes.isEmpty)
    }

    @Test("an unknown version stops alone and names the known ones")
    func unknownVersion() throws {
        // Given/When: a file of a later version, which also breaks another rule.
        let problems = try Fixture.problems(["2024-11-15": "2031-01-01", "\"points\" : 5": "\"points\" : 500"])

        // Then: nothing else is read from a shape armador does not know.
        #expect(problems == ["meta.version 2031-01-01 is not known (known: 2024-11-15)"])
    }

    @Test("a kind armador does not support is named, and an empty one is let through")
    func unsupportedKinds() throws {
        // Given/When: a file with activities, an unknown kind and an empty list of challenges.
        let problems = try Fixture.problems(["\"resources\" : {": """
        "resources" : { "activities" : [ { "localID" : "x" } ], "challenges" : [ ], "novelties" : { "a" : 1 },
        """])

        // Then: the two that hold something are problems.
        #expect(problems == [
            "activities: this kind of resource is not supported (achievements and leaderboards are)",
            "novelties: this kind of resource is not supported (achievements and leaderboards are)"
        ])
    }

    @Test("a picture that is missing or outside the bundle is a problem", arguments: [
        ("en-GB\\/second.png", "en-GB\\/gone.png", "the picture en-GB/gone.png does not exist"),
        ("en-GB\\/second.png", "..\\/second.png", "the picture ../second.png is outside the bundle")
    ])
    func missingPicture(old: String, new: String, problem: String) throws {
        // Given/When: one key that names such a file.
        let problems = try Fixture.problems([old: new])

        // Then: the key and the file are named, once.
        #expect(problems == ["achievementImages \(Fixture.second)-en-GB: \(problem)"])
    }

    @Test("points over the limit of one achievement and of all are both told")
    func points() throws {
        // Given: the fixture's second achievement with more points than an app may give in total.
        // When: it is checked.
        let problems = try Fixture.problems(["\"points\" : 10": "\"points\" : 1001"])

        // Then: both limits are named.
        #expect(problems == [
            "achievement \(Fixture.second): 1001 points, outside 0 to 100",
            "achievements: 1006 points in total, over the limit of 1000"
        ])
    }

    @Test("an incomplete localization and an incomplete entry are named with the field")
    func missingFields() throws {
        // Given/When: a localization with an empty name, one with no text to show before, and an entry with no
        // reference name.
        let problems = try Fixture.problems([
            "\"name\" : \"First win\"": "\"name\" : \"\"",
            "\"beforeEarnedDescription\" : \"Win two games\",": "",
            "\"referenceName\" : \"Best\",": ""
        ])

        // Then: all three are told together.
        #expect(problems == [
            "achievement \(Fixture.first), en-GB: name is missing",
            "achievement \(Fixture.second), en-GB: beforeEarnedDescription is missing",
            "leaderboard \(Fixture.board): referenceName is missing"
        ])
    }

    @Test("a value of the wrong type is a problem")
    func wrongType() throws {
        // Given/When: a flag written as a text.
        let problems = try Fixture.problems(["\"points\" : 5": "\"points\" : \"five\""])

        // Then: the value is shown.
        #expect(problems == ["achievement \(Fixture.first): points has a value of the wrong type, \"five\""])
    }

    @Test("an entry with no localization, and a localization and a picture of no entry, are problems")
    func orphans() throws {
        // Given/When: the second achievement renamed where it is declared, and nowhere else.
        let problems = try Fixture.problems([
            "\"vendorIdentifier\" : \"\(Fixture.second)\"": "\"vendorIdentifier\" : \"com.example.game.renamed\"",
            "\"\(Fixture.first)-es-ES\"": "\"\(Fixture.first)-fr-FR\""
        ])

        // Then: both ends are told, the picture of a language the entry does not have, and the language
        // that picture was taken from.
        #expect(problems == [
            "achievement \(Fixture.first), es-ES: it has no picture",
            "achievementImages: no achievement localization matches the key \(Fixture.first)-fr-FR",
            "achievement com.example.game.renamed: it has no localization",
            "achievementLocalizations: no achievement has the vendorIdentifier \(Fixture.second)"
        ])
    }

    @Test("a localization without a picture is a problem")
    func localizationWithoutPicture() throws {
        // Given/When: a language whose picture is not in the file.
        let problems = try Fixture.problems([
            "\"\(Fixture.first)-es-ES\" : [ { \"localID\" : \"b\", \"url\" : \"en-GB\\/first.png\" } ],": ""
        ])

        // Then: the localization is named, and the file is refused.
        #expect(problems == ["achievement \(Fixture.first), es-ES: it has no picture"])
    }

    @Test("a valid file's unknown attribute is told as a note")
    func notes() throws {
        // Given/When: an attribute armador does not know.
        let bundle = try Fixture.bundle(["\"points\" : 5,": "\"points\" : 5, \"sparkle\" : 3,"])

        // Then: the file is valid and says what is left out.
        #expect(bundle.notes == ["achievement attribute sparkle is not known to armador and is not compared"])
    }

    @Test("the bundle is read from a folder, its document missing or not")
    func folder() throws {
        // Given: a bundle folder with the document and its pictures.
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).gamekit")
        defer { try? FileManager.default.removeItem(at: folder) }
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("en-GB"), withIntermediateDirectories: true)
        for (path, size) in Fixture.pictures {
            try Data(count: size).write(to: folder.appendingPathComponent(path))
        }

        // When/Then: without the document it is a problem; with it, the same bundle as from memory.
        #expect(throws: GameCenterBundleError(problems: ["gameCenterResources.json is missing or cannot be read"])) {
            try GameCenterBundle.read(folder: folder)
        }
        try Data(Fixture.json.utf8).write(to: folder.appendingPathComponent(GameCenterBundle.documentName))
        #expect(try GameCenterBundle.read(folder: folder) == Fixture.bundle())
    }
}
