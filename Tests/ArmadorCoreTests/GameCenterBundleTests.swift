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

    @Test("a picture outside the bundle is a problem")
    func pictureOutside() throws {
        // Given/When: one key that names such a file.
        let problems = try Fixture.problems(["en-GB\\/second.png": "..\\/second.png"])

        // Then: the key and the file are named, once.
        #expect(problems == ["achievementImages \(Fixture.second)-en-GB: the picture ../second.png is outside the bundle"])
    }

    @Test("a picture file that is missing is one problem, however many languages use it")
    func missingPicture() throws {
        // Given/When: a missing file two languages share, and one a single language uses.
        let problems = try Fixture.problems(["en-GB\\/first.png": "en-GB\\/gone.png", "en-GB\\/best.png": "en-GB\\/lost.png"])

        // Then: each file is one line, with how many use it and the first of them.
        #expect(problems == [
            "the picture en-GB/gone.png does not exist: used by 2 localization(s), the first "
                + "achievementImages \(Fixture.first)-en-GB",
            "the picture en-GB/lost.png does not exist: used by 1 localization(s), the first "
                + "leaderboardImages \(Fixture.board)-en-GB"
        ])
    }

    @Test("a file that is no picture is one problem, however many languages use it")
    func noPicture() throws {
        // Given/When: a text under a picture's name, shared by two languages.
        let problems = try Fixture.problems { path in
            path == "en-GB/first.png" ? Data("This is a text, not a picture.".utf8) : Fixture.picture(path)
        }

        // Then: the file is one line.
        #expect(problems == [
            "the picture en-GB/first.png is no PNG or JPEG file: used by 2 localization(s), the first "
                + "achievementImages \(Fixture.first)-en-GB"
        ])
    }

    @Test("a TIFF is refused as no PNG or JPEG")
    func tiff() throws {
        // Given/When: a TIFF under a picture's name.
        let problems = try Fixture.problems { path in
            path == "en-GB/best.png" ? Data(GameCenterPictureHeaderTests.littleTIFF) : Fixture.picture(path)
        }

        // Then: the file is one line.
        #expect(problems == [
            "the picture en-GB/best.png is no PNG or JPEG file: used by 1 localization(s), the first "
                + "leaderboardImages \(Fixture.board)-en-GB"
        ])
    }

    @Test("a picture that is not 1024 by 1024 pixels is a problem with its pixels", arguments: [
        ("en-GB/first.png", 512, 512, "used by 2 localization(s), the first achievementImages \(Fixture.first)-en-GB"),
        ("en-GB/best.png", 1318, 742, "used by 1 localization(s), the first leaderboardImages \(Fixture.board)-en-GB")
    ])
    func otherSize(path: String, width: Int, height: Int, uses: String) throws {
        // Given/When: one picture of that size, which Apple's design guidelines give and its help pages do not.
        let problems = try Fixture.problems { $0 == path ? Fixture.png(width: width, height: height) : Fixture.picture($0) }

        // Then: one line tells the size and the one App Store Connect takes.
        #expect(problems == [
            "the picture \(path) is \(width) × \(height) pixels, and App Store Connect takes 1024 × 1024: \(uses)"
        ])
    }

    @Test("a leaderboard localization without a picture is valid")
    func leaderboardWithoutPicture() throws {
        // Given/When: the leaderboard's only picture taken out of the file.
        let bundle = try Fixture.bundle([
            "\"\(Fixture.board)-en-GB\" : [ { \"localID\" : \"d\", \"url\" : \"en-GB\\/best.png\" } ]": ""
        ])

        // Then: the localization is there without one, and nothing is noted.
        #expect(bundle.entries[2].localizations[0].picture == nil)
        #expect(bundle.notes.isEmpty)
    }

    @Test("a picture file is read once, however many languages use it")
    func readOnce() throws {
        // Given: a record of the files asked for.
        final class Record {
            var paths: [String] = []
        }
        let record = Record()

        // When: the file is checked.
        _ = try Fixture.bundle { path in
            record.paths.append(path)
            return Fixture.picture(path)
        }

        // Then: each file was asked for once.
        #expect(record.paths.sorted() == Fixture.pictures.keys.sorted())
    }

    @Test("a value App Store Connect does not know is a problem that names those it takes", arguments: [
        ("\"defaultFormatter\" : \"INTEGER\"", "\"defaultFormatter\" : \"NOPE\"", "", "defaultFormatter"),
        ("\"formatterOverride\" : \"INTEGER\"", "\"formatterOverride\" : \"NOPE\"", ", en-GB", "formatterOverride"),
        ("\"scoreSortType\" : \"DESC\"", "\"scoreSortType\" : \"NOPE\"", "", "scoreSortType"),
        ("\"submissionType\" : \"BEST_SCORE\"", "\"submissionType\" : \"NOPE\"", "", "submissionType"),
        ("\"visibility\" : \"SHOW_FOR_ALL\"", "\"visibility\" : \"NOPE\"", "", "visibility")
    ])
    func unknownChoice(old: String, new: String, place: String, attribute: String) throws {
        // Given/When: one attribute with a value of no kind.
        let problems = try Fixture.problems([old: new])

        // Then: the place, the attribute and what it takes are named.
        let known = try #require(GameCenterKind.leaderboard.choices[attribute])
        #expect(problems == [
            "leaderboard \(Fixture.board)\(place): \(attribute) \"NOPE\" is not a value App Store Connect takes "
                + "(\(known.joined(separator: ", ")))"
        ])
    }

    @Test("points that are no whole number and a date that is no date are problems")
    func unusableNumberAndDate() throws {
        // Given/When: half a point, and a start that names no moment.
        let problems = try Fixture.problems([
            "\"points\" : 5": "\"points\" : 5.5",
            "\"scoreRangeEnd\" : null": "\"scoreRangeEnd\" : null, \"recurrenceStartDate\" : \"soon\", "
                + "\"recurrenceDuration\" : \"P1D\", \"recurrenceRule\" : \"FREQ=DAILY\""
        ])

        // Then: both are told.
        #expect(problems == [
            "achievement \(Fixture.first): 5.5 points, not a whole number",
            "leaderboard \(Fixture.board): recurrenceStartDate has a value of the wrong type, \"soon\""
        ])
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

    @Test("a narrow no-break space in a text is a problem, and another unusual space a note")
    func spaces() throws {
        // Given/When: a name with the space App Store Connect refused, as French numbers have it.
        let problems = try Fixture.problems(["\"name\" : \"First win\"": "\"name\" : \"First\u{202F}win\""])

        // Then: the field and the character are named.
        #expect(problems == [
            "achievement \(Fixture.first), en-GB: name holds a narrow no-break space (U+202F), which App Store Connect refuses"
        ])

        // Given/When: a name with a no-break space, which nobody has seen refused.
        let bundle = try Fixture.bundle(["\"name\" : \"First win\"": "\"name\" : \"First\u{A0}win\""])

        // Then: the file is valid, and a note says what may happen.
        #expect(bundle.notes == [
            "achievement \(Fixture.first), en-GB: name holds an unusual space (U+00A0); App Store Connect refuses some"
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
        for path in Fixture.pictures.keys {
            try Fixture.picture(path)?.write(to: folder.appendingPathComponent(path))
        }

        // When/Then: without the document it is a problem; with it, the same bundle as from memory.
        #expect(throws: GameCenterBundleError(problems: ["gameCenterResources.json is missing or cannot be read"])) {
            try GameCenterBundle.read(folder: folder)
        }
        try Data(Fixture.json.utf8).write(to: folder.appendingPathComponent(GameCenterBundle.documentName))
        #expect(try GameCenterBundle.read(folder: folder) == Fixture.bundle())
    }
}
