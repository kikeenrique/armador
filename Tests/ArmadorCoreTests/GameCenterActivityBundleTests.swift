//
//  GameCenterActivityBundleTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("The activities of the Game Center resources file")
struct GameCenterActivityBundleTests {
    private typealias Fixture = GameCenterActivityFixture

    @Test("a file with an activity is valid, its picture in whatever pixels")
    func valid() throws {
        // Given/When/Then: the fixture, whose activity has a picture that is no square.
        #expect(try Fixture.problems().isEmpty)
        #expect(try Fixture.bundle().notes.isEmpty)
    }

    @Test("an activity without its reference name or its identifier is a problem", arguments: [
        ("\"referenceName\" : \"Play\", ", "activity \(GameCenterActivityFixture.play): referenceName is missing"),
        (",\n        \"vendorIdentifier\" : \"\(GameCenterActivityFixture.play)\"",
         "activity number 1: vendorIdentifier is missing")
    ])
    func missingFields(removed: String, problem: String) throws {
        // Given/When: the file without that field.
        let problems = try Fixture.problems([(removed, "")])

        // Then: it is told.
        #expect(problems.contains(problem), "\(problems)")
    }

    @Test("an identifier over 100 bytes is a problem of an activity too")
    func longIdentifier() throws {
        // Given/When: every mention of the activity under a longer name.
        let long = Fixture.play + String(repeating: "x", count: 100)
        let problems = try Fixture.problems([(Fixture.play, long)]) { _ in Fixture.picture(Fixture.picturePath) }

        // Then: the limit is named.
        #expect(problems.contains { $0.hasPrefix("activity \(long): vendorIdentifier is 130 bytes long") }, "\(problems)")
    }

    @Test("a narrow no-break space in an activity's text is a problem, and another unusual space or locale a note")
    func texts() throws {
        // Given/When: a description with the space App Store Connect refuses.
        let problems = try Fixture.problems([("Play a level", "Play a\u{202F}level")])

        // Then: the field is named.
        #expect(problems == [
            "activity \(Fixture.play), en-GB: description holds a narrow no-break space (U+202F), which App Store Connect refuses"
        ])

        // Given/When: a no-break space, in a language Apple's table does not hold.
        let bundle = try Fixture.bundle([
            ("Play a level", "Play a\u{A0}level"),
            ("\"description\" : \"Play a\u{A0}level\", \"locale\" : \"en-GB\"",
             "\"description\" : \"Play a\u{A0}level\", \"locale\" : \"xx-XX\"")
        ])

        // Then: both are notes.
        #expect(bundle.notes.count == 2)
        #expect(bundle.notes.allSatisfy { $0.hasPrefix("activity \(Fixture.play), xx-XX: ") }, "\(bundle.notes)")
    }

    @Test("a play style App Store Connect does not know is a problem that names those it takes")
    func playStyle() throws {
        // Given/When: a style of no kind.
        let problems = try Fixture.problems([("\"playStyle\" : null", "\"playStyle\" : \"SOLO\"")])

        // Then: the value and what is taken are named.
        #expect(problems == [
            "activity \(Fixture.play): playStyle \"SOLO\" is not a value App Store Connect takes (ASYNCHRONOUS, SYNCHRONOUS)"
        ])
    }

    @Test("a localization, a picture and a link of no activity are problems")
    func orphans() throws {
        // Given/When: the activity renamed where it is declared, and nowhere else.
        let problems = try Fixture.problems([
            ("\"vendorIdentifier\" : \"\(Fixture.play)\"", "\"vendorIdentifier\" : \"com.example.game.activity.new\"")
        ])

        // Then: both ends of each are told.
        #expect(problems == [
            "activity com.example.game.activity.new: it has no localization",
            "activity com.example.game.activity.new: it has no default picture",
            "gameActivityLocalizations: no activity has the vendorIdentifier \(Fixture.play)",
            "gameActivityDefaultImages: no activity has the vendorIdentifier \(Fixture.play)",
            "gameActivityAssociatedResources: no activity has the vendorIdentifier \(Fixture.play)"
        ])
    }

    @Test("a link to a leaderboard the file does not hold is a problem")
    func unknownLeaderboard() throws {
        // Given/When: a link to such a one.
        let problems = try Fixture.problems([
            (Fixture.links, "[ \"Leaderboard\", { \"\(Fixture.play)\" : [ \"com.example.game.leaderboard.gone\" ] } ]")
        ])

        // Then: the activity and the leaderboard are named.
        #expect(problems == [
            "gameActivityAssociatedResources \(Fixture.play): no leaderboard has the vendorIdentifier "
                + "com.example.game.leaderboard.gone"
        ])
    }

    @Test("two activities linked to one leaderboard are a note, since App Store Connect gives a leaderboard one")
    func sharedLeaderboard() throws {
        // Given/When: a second activity, linked to the first one's leaderboard.
        let second = "com.example.game.activity.second"
        let bundle = try Fixture.bundle([
            (
                "\"gameActivities\" : [",
                "\"gameActivities\" : [ { \"referenceName\" : \"Two\", \"vendorIdentifier\" : \"\(second)\" },"
            ),
            (Fixture.links, "[ \"Leaderboard\", { \"\(Fixture.play)\" : [ \"\(Fixture.other)\" ], "
                + "\"\(second)\" : [ \"\(Fixture.other)\" ] } ]"),
            ("\"gameActivityDefaultImages\" : {",
             "\"gameActivityDefaultImages\" : { \"\(second)\" : { \"url\" : \"\(Fixture.picturePath)\" },"),
            ("\"gameActivityLocalizations\" : {",
             "\"gameActivityLocalizations\" : { \"\(second)\" : [ { \"locale\" : \"en-GB\", \"name\" : \"Two\" } ],")
        ])

        // Then: the file is valid, and the leaderboard is named.
        #expect(bundle.entries.suffix(2).map(\.links) == [[Fixture.other], [Fixture.other]])
        #expect(bundle.notes == [
            "leaderboard \(Fixture.other): linked to 2 activities; App Store Connect's interface gives a leaderboard one"
        ])
    }

    @Test("a link to another kind than leaderboards is a problem that names the word")
    func otherWord() throws {
        // Given/When: links to an achievement.
        let problems = try Fixture.problems([
            (Fixture.links, "[ \"Achievement\", { \"\(Fixture.play)\" : [ \"\(GameCenterFixture.first)\" ] } ]")
        ])

        // Then: the word is told, with what armador sends.
        #expect(problems == [
            "gameActivityAssociatedResources: it links activities to Achievement, and armador sends leaderboard links only"
        ])
    }

    @Test("links in another shape are a problem, and none are not", arguments: [
        ("{ \"a\" : 1 }", 1), ("[ \"Leaderboard\" ]", 1), ("[ { } ]", 1), ("[ \"Leaderboard\", [ ] ]", 1),
        ("[ \"Leaderboard\", { \"\(GameCenterActivityFixture.play)\" : [ 7 ] } ]", 1),
        ("[ \"Leaderboard\", { \"\(GameCenterActivityFixture.play)\" : \"x\" } ]", 1),
        ("[ ]", 0), ("{ }", 0), ("null", 0), ("[ \"Leaderboard\", { } ]", 0)
    ])
    func shapeOfLinks(value: String, count: Int) throws {
        // Given/When: the links as that value.
        let problems = try Fixture.problems([(Fixture.links, value)])

        // Then: a shape armador cannot read is one line.
        #expect(problems.count == count, "\(problems)")
        #expect(problems.allSatisfy { $0.hasPrefix("gameActivityAssociatedResources") }, "\(problems)")
    }

    @Test("a picture per language and an address to fall back on are problems when the file holds one", arguments: [
        "gameActivityImages", "gameActivityFallbackURLs"
    ])
    func notSentYet(key: String) throws {
        // Given/When: the key with something in it, and empty.
        let problems = try Fixture.problems([("\"gameActivities\" :", "\"\(key)\" : { \"a\" : \"b\" }, \"gameActivities\" :")])
        let none = try Fixture.problems([("\"gameActivities\" :", "\"\(key)\" : { }, \"gameActivities\" :")])

        // Then: only the first is told.
        #expect(problems == ["\(key): armador does not send it yet"])
        #expect(none.isEmpty)
    }

    @Test("an activity without a default picture is a problem")
    func noPicture() throws {
        // Given/When: the picture taken out of the file.
        let problems = try Fixture.problems([
            ("{ \"\(Fixture.play)\" : { \"localID\" : \"\(Fixture.play)\", \"url\" : \"\(Fixture.picturePath)\" } }", "{ }")
        ])

        // Then: the activity is named.
        #expect(problems == ["activity \(Fixture.play): it has no default picture"])
    }

    @Test(
        "a default picture that is not there, is no picture, is outside the bundle or has no file is one problem",
        arguments: zip([
            (nil, GameCenterActivityFixture.picturePath),
            (Data("A text.".utf8), GameCenterActivityFixture.picturePath),
            (nil, "../a.png"),
            (nil, "")
        ] as [(Data?, String)], [
            "the picture \(GameCenterActivityFixture.picturePath) does not exist",
            "the picture \(GameCenterActivityFixture.picturePath) is no PNG or JPEG file",
            "the picture ../a.png is outside the bundle",
            "it names no picture file"
        ])
    )
    func badPicture(file: (data: Data?, url: String), problem: String) throws {
        // Given/When: the activity's picture as that file.
        let problems = try Fixture.problems([("\"url\" : \"\(Fixture.picturePath)\"", "\"url\" : \"\(file.url)\"")]) { path in
            path == Fixture.picturePath ? file.data : Fixture.picture(path)
        }

        // Then: it is told once, by the activity.
        #expect(problems == ["gameActivityDefaultImages \(Fixture.play): \(problem)"])
    }
}
