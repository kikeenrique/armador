//
//  GameCenterEntryRulesTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("The limits Apple states for Game Center resources")
struct GameCenterEntryRulesTests {
    private typealias Fixture = GameCenterFixture

    private static let recurrence = [
        "recurrenceDuration": "\"P1D\"", "recurrenceRule": "\"FREQ=DAILY\"", "recurrenceStartDate": "\"2030-01-02T03:04:05Z\""
    ]

    /// The fixture's changes that add `count` complete entries of `kind` to those it has.
    private static func adding(_ count: Int, _ kind: GameCenterKind) -> [String: String] {
        let ids = (0 ..< count).map { "com.example.game.more\($0)" }
        let isBoard = kind == .leaderboard
        let picture = isBoard ? "best" : "first"
        let entry = isBoard
            ? "\"defaultFormatter\" : \"INTEGER\", \"scoreSortType\" : \"DESC\", \"submissionType\" : \"BEST_SCORE\""
            : "\"points\" : 0, \"repeatable\" : false, \"showBeforeEarned\" : true"
        let text = isBoard ? "" : ", \"beforeEarnedDescription\" : \"B\", \"afterEarnedDescription\" : \"A\""
        return [
            "\"\(kind.entriesKey)\" : [": "\"\(kind.entriesKey)\" : [" + ids.map {
                "{ \"vendorIdentifier\" : \"\($0)\", \"referenceName\" : \"More\", \(entry) },"
            }
            .joined(),
            "\"\(kind.localizationsKey)\" : {": "\"\(kind.localizationsKey)\" : {" + ids.map {
                "\"\($0)\" : [ { \"locale\" : \"en-GB\", \"name\" : \"More\"\(text) } ],"
            }
            .joined(),
            "\"\(kind.imagesKey)\" : {": "\"\(kind.imagesKey)\" : {" + ids.map {
                "\"\($0)-en-GB\" : [ { \"url\" : \"en-GB/\(picture).png\" } ],"
            }
            .joined()
        ]
    }

    /// The change that gives the fixture's leaderboard more attributes, each value as JSON.
    private static func board(_ attributes: [String: String]) -> [String: String] {
        let text = attributes.sorted { $0.key < $1.key }.map { "\"\($0.key)\" : \($0.value)" }.joined(separator: ", ")
        return ["\"scoreRangeEnd\" : null, \"scoreRangeStart\" : null": text]
    }

    @Test("an identifier of 100 characters is taken and one of 101 is a problem, for each kind",
          arguments: [Fixture.second, Fixture.board])
    func identifierLength(identifier: String) throws {
        // Given: the longest identifier, and one longer by a character.
        let longest = identifier + String(repeating: "x", count: 100 - identifier.count)
        let kind = identifier == Fixture.board ? "leaderboard" : "achievement"

        // When/Then: the first passes, and the second is told with its length and the limit.
        #expect(try Fixture.problems([identifier: longest]).isEmpty)
        #expect(try Fixture.problems([identifier: longest + "x"]) == [
            "\(kind) \(longest)x: vendorIdentifier is 101 bytes long, over the limit of 100 single-byte characters"
        ])
    }

    @Test("an identifier is measured in bytes, since the limit assumes characters of one")
    func identifierBytes() throws {
        // Given: 100 characters, one of them of two bytes.
        let identifier = Fixture.board + String(repeating: "x", count: 99 - Fixture.board.count) + "é"

        // When/Then: it is over the limit.
        #expect(try Fixture.problems([Fixture.board: identifier]) == [
            "leaderboard \(identifier): vendorIdentifier is 101 bytes long, over the limit of 100 single-byte characters"
        ])
    }

    @Test("a locale outside Apple's table is a note that names it and the table")
    func unknownLocale() throws {
        // Given/When: Spanish under a code of no region, with its picture under the same one.
        let bundle = try Fixture.bundle([
            "\"locale\" : \"es-ES\"": "\"locale\" : \"es\"", "\(Fixture.first)-es-ES": "\(Fixture.first)-es"
        ])

        // Then: the file is valid, with one line for the localization.
        #expect(bundle.notes == [
            "achievement \(Fixture.first), es: the locale es is not in Apple's table of locale shortcodes (App Store Connect "
                + "API, \"Managing metadata in your app by using locale shortcodes\")"
        ])
    }

    @Test("Apple's table has fifty locales, none twice")
    func localeTable() {
        // Given/When/Then: as many as the page says there are languages.
        #expect(GameCenterLocales.all.count == 50)
        #expect(Set(GameCenterLocales.all).count == 50)
    }

    @Test("a hundred achievements are taken and one more is a problem")
    func achievementCount() throws {
        // Given/When/Then: the fixture's two with 98 more, then with 99 more.
        #expect(try Fixture.problems(Self.adding(98, .achievement)).isEmpty)
        #expect(try Fixture.problems(Self.adding(99, .achievement)) == [
            "achievements: 101 in the file, over the limit of 100 for an app"
        ])
    }

    @Test("over a hundred leaderboards is a note about leaderboard sets, and over five hundred a problem")
    func leaderboardCount() throws {
        // Given/When/Then: the fixture's one with 99, 100, 499 and 500 more.
        #expect(try Fixture.bundle(Self.adding(99, .leaderboard)).notes.isEmpty)
        #expect(try Fixture.bundle(Self.adding(100, .leaderboard)).notes == [
            "leaderboards: 101 in the file; App Store Connect takes more than 100 only for an app with leaderboard sets"
        ])
        #expect(try Fixture.problems(Self.adding(499, .leaderboard)).isEmpty)
        #expect(try Fixture.problems(Self.adding(500, .leaderboard)) == [
            "leaderboards: 501 in the file, over the limit of 500 for an app"
        ])
    }

    @Test("a score range with one end or with two equal ends is a problem", arguments: [
        (["scoreRangeStart": "10", "scoreRangeEnd": "null"],
         "scoreRangeStart is 10 and scoreRangeEnd is missing: App Store Connect takes both or neither"),
        (["scoreRangeEnd": "\"20\""],
         "scoreRangeEnd is 20 and scoreRangeStart is missing: App Store Connect takes both or neither"),
        (["scoreRangeStart": "10", "scoreRangeEnd": "10"],
         "scoreRangeStart and scoreRangeEnd are both 10: App Store Connect takes two that differ")
    ])
    func scoreRange(attributes: [String: String], problem: String) throws {
        // Given/When/Then: the leaderboard and the values are named.
        #expect(try Fixture.problems(Self.board(attributes)) == ["leaderboard \(Fixture.board): \(problem)"])
    }

    @Test("a score range in order is taken, and one upside down is a note")
    func scoreRangeOrder() throws {
        // Given/When/Then: 0 is a value like another, and the wrong order is told.
        #expect(try Fixture.bundle(Self.board(["scoreRangeStart": "0", "scoreRangeEnd": "10"])).notes.isEmpty)
        #expect(try Fixture.bundle(Self.board(["scoreRangeStart": "20", "scoreRangeEnd": "10"])).notes == [
            "leaderboard \(Fixture.board): scoreRangeStart 20 is over scoreRangeEnd 10; no page found says whether App Store "
                + "Connect takes that"
        ])
    }

    @Test("a recurring leaderboard has its start, duration and rule together", arguments: [
        ["recurrenceDuration"], ["recurrenceRule"], ["recurrenceStartDate"], ["recurrenceDuration", "recurrenceRule"]
    ])
    func recurrence(missing: [String]) throws {
        // Given: a leaderboard with all three, and one without those of `missing`.
        let incomplete = Self.recurrence.filter { !missing.contains($0.key) }

        // When/Then: the whole one passes, and what the other lacks is named.
        #expect(try Fixture.problems(Self.board(Self.recurrence)).isEmpty)
        #expect(try Fixture.problems(Self.board(incomplete)) == [
            "leaderboard \(Fixture.board): it recurs and \(missing.joined(separator: ", ")) is missing: a recurring "
                + "leaderboard takes recurrenceDuration, recurrenceRule and recurrenceStartDate together"
        ])
    }
}
