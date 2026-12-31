//
//  GameCenterActivityComparisonTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("The activities of the file against App Store Connect, and what --apply writes of them")
struct GameCenterActivityComparisonTests {
    private typealias Fixture = GameCenterActivityFixture

    private static let place = GameCenterPlace(kind: .activity, vendorIdentifier: Fixture.play)
    private static let file = GameCenterPictureFile(path: Fixture.picturePath, size: Fixture.pictureSize)

    /// App Store Connect holding the file, each entry's version in preparation, except as the arguments say of
    /// the activity.
    private static func remote(state: String = "PREPARE_FOR_SUBMISSION",
                               attributes: [String: GameCenterValue] = [:],
                               name: String = "Play",
                               picture: GameCenterPicture? = GameCenterPicture(id: "picture",
                                                                               fileSize: Fixture.pictureSize,
                                                                               deliveryState: "COMPLETE"),
                               links: [String] = [GameCenterFixture.board, Fixture.other],
                               hasUnreadLinks: Bool = false,
                               others: [GameCenterEntry] = []) throws -> GameCenterRemoteState {
        let entries = try Fixture.bundle().entries.map { entry in
            let isActivity = entry.kind == .activity
            return GameCenterEntry(id: "id-\(entry.vendorIdentifier)",
                                   kind: entry.kind,
                                   vendorIdentifier: entry.vendorIdentifier,
                                   attributes: isActivity ? entry.attributes.merging(attributes) { $1 } : entry.attributes,
                                   localizations: entry.localizations.map { localization in
                                       GameCenterLocalization(
                                           id: "text",
                                           locale: localization.locale,
                                           attributes: isActivity
                                               ? localization.attributes.merging(["name": .text(name)]) { $1 }
                                               : localization.attributes,
                                           picture: localization.picture.map {
                                               GameCenterPicture(id: "p", fileSize: $0.fileSize, deliveryState: "COMPLETE")
                                           }
                                       )
                                   },
                                   version: GameCenterEntryVersion(id: "version", number: 1, state: isActivity ? state : "LIVE"),
                                   picture: isActivity ? picture : nil,
                                   links: isActivity ? links : [],
                                   hasUnreadLinks: isActivity && hasUnreadLinks)
        }
        return GameCenterRemoteState(isEnabled: true, detailID: "detail", entries: entries + others)
    }

    private static func comparison(_ remote: GameCenterRemoteState) throws -> GameCenterComparison {
        try GameCenterComparison(bundle: Fixture.bundle(), remote: remote)
    }

    @Test("the same on both sides is unchanged, and there is nothing to write")
    func unchanged() throws {
        // Given/When: App Store Connect holding the file.
        let comparison = try Self.comparison(Self.remote())

        // Then: the activity, its picture and its links are counted, and nothing else is told.
        #expect(GameCenterReport.summary(comparison) == [
            "achievements   2 unchanged",
            "leaderboards   2 unchanged",
            "activities     1 unchanged",
            "localizations  6 unchanged",
            "pictures       5 unchanged",
            "links          2 unchanged"
        ])
        #expect(GameCenterReport.details(comparison).isEmpty)
        #expect(comparison.isSettled)
        let plan = GameCenterPlan(comparison: comparison)
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.isEmpty)
    }

    @Test("for an app without Game Center the activity comes after the leaderboards, and its links last")
    func everything() throws {
        // Given/When: an app with no record.
        let comparison = try Self.comparison(.disabled)
        let steps = GameCenterPlan(comparison: comparison).steps

        // Then: the activity is one line, and each of its steps is after what it needs.
        #expect(GameCenterReport.details(comparison).last
            == "+ activity \(Fixture.play): new, 1 localization(s), 1 picture(s), 2 link(s)")
        #expect(steps.filter { $0.description.contains("activity") } == [
            .createEntry(Self.place, ["referenceName": .text("Play"), "supportsPartyCode": .flag(false)]),
            .createLocalization(GameCenterPlace(kind: .activity, vendorIdentifier: Fixture.play, locale: "en-GB"),
                                ["description": .text("Play a level"), "name": .text("Play")]),
            .sendPicture(Self.place, Self.file),
            .linkLeaderboards(Self.place, [GameCenterFixture.board, Fixture.other])
        ])
        let lastLeaderboard = try #require(steps.lastIndex { $0.description.hasPrefix("create entry: leaderboard") })
        let activity = try #require(steps.firstIndex { $0.description.hasPrefix("create entry: activity") })
        #expect(lastLeaderboard < activity)
        #expect(steps.last?.kind == .linkLeaderboards)
    }

    @Test("verbose shows what a new activity is written with, its picture with its pixels")
    func verbose() throws {
        // Given/When: an app with no record.
        let lines = try GameCenterReport.details(Self.comparison(.disabled), verbose: true)

        // Then: the activity ends the list.
        #expect(lines.suffix(10) == [
            "+ activity \(Fixture.play): new, 1 localization(s), 1 picture(s), 2 link(s)",
            "    referenceName: \"Play\"",
            "    supportsPartyCode: false",
            "    + en-GB: new",
            "        description: \"Play a level\"",
            "        name: \"Play\"",
            "    + default picture new",
            "        picture: \(Fixture.picturePath), 3840 × 2160 pixels",
            "    + link to leaderboard \(GameCenterFixture.board): new",
            "    + link to leaderboard \(Fixture.other): new"
        ])
    }

    @Test("an attribute, a text, a picture and a link that differ are told, and written but for the picture")
    func changed() throws {
        // Given: other values, a picture of another size, one link missing and one only App Store Connect has.
        let comparison = try Self.comparison(Self.remote(attributes: ["referenceName": .text("Start")],
                                                         name: "Start",
                                                         picture: GameCenterPicture(id: "picture", fileSize: 90),
                                                         links: [GameCenterFixture.board, "com.example.game.leaderboard.old"]))

        // When: the plan is made.
        let plan = GameCenterPlan(comparison: comparison)

        // Then: each is one line, the link that is only there among them.
        #expect(GameCenterReport.details(comparison) == [
            "~ activity \(Fixture.play): changed, version 1 PREPARE_FOR_SUBMISSION",
            "    referenceName: \"Start\" → \"Play\"",
            "    ~ en-GB: changed; name: \"Start\" → \"Play\"",
            "    ~ default picture changed (90 → 400 bytes)",
            "    ? link to leaderboard com.example.game.leaderboard.old: only in App Store Connect",
            "    + link to leaderboard \(Fixture.other): new"
        ])
        // And: the picture is not replaced and no link is taken away.
        #expect(plan.steps == [
            .updateEntry(Self.place, ["referenceName": .text("Play")]),
            .updateLocalization(GameCenterPlace(kind: .activity, vendorIdentifier: Fixture.play, locale: "en-GB"),
                                ["name": .text("Play")]),
            .linkLeaderboards(Self.place, [Fixture.other])
        ])
        #expect(plan.skipped == [
            "activity \(Fixture.play): its picture has another size (90 bytes, the file's 400) and armador deletes nothing: "
                + "delete it in App Store Connect and run this again, skipped"
        ])
    }

    @Test("a link only App Store Connect has is told, left, and does not keep the result from being complete")
    func linkOnlyRemote() throws {
        // Given/When: one link more than the file has.
        let comparison = try Self.comparison(Self.remote(links: [GameCenterFixture.board, Fixture.other, "com.example.game.old"]))

        // Then: it is one line and no step.
        #expect(GameCenterReport.details(comparison).last
            == "    ? link to leaderboard com.example.game.old: only in App Store Connect")
        #expect(comparison.isSettled)
        #expect(GameCenterPlan(comparison: comparison).steps.isEmpty)
        #expect(GameCenterPlan(comparison: comparison).skipped.isEmpty)
    }

    @Test("a missing link keeps the result from being complete")
    func linkMissing() throws {
        // Given/When/Then: App Store Connect without the links.
        #expect(try !Self.comparison(Self.remote(links: [])).isSettled)
    }

    @Test("an activity whose newest version is not in preparation is skipped whole, its picture and links too")
    func notEditable() throws {
        // Given: a live activity with another name, no picture and no links.
        let comparison = try Self.comparison(Self.remote(state: "LIVE", name: "Start", picture: nil, links: []))

        // When: the plan is made.
        let plan = GameCenterPlan(comparison: comparison)

        // Then: one line, and nothing written.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped == ["activity \(Fixture.play): needs a new version, skipped (version 1 is LIVE)"])
    }

    @Test("a default picture is sent when missing, resumed when waiting and left when it failed", arguments: [
        (nil, GameCenterWriteStep.Kind.sendPicture),
        ("AWAITING_UPLOAD", .resumePicture),
        ("FAILED", nil),
        ("UPLOAD_COMPLETE", nil)
    ] as [(String?, GameCenterWriteStep.Kind?)])
    func pictureStates(state: String?, step: GameCenterWriteStep.Kind?) throws {
        // Given: App Store Connect with the picture in that state, or with none.
        let picture = state.map { GameCenterPicture(id: "picture", fileSize: Fixture.pictureSize, deliveryState: $0) }
        let comparison = try Self.comparison(Self.remote(picture: picture))

        // When: the plan is made.
        let plan = GameCenterPlan(comparison: comparison)

        // Then: the step, the skipped line and the problem of the summary.
        #expect(plan.steps.map(\.kind) == [step].compactMap(\.self))
        #expect(plan.skipped.count == (state == "FAILED" ? 1 : 0))
        #expect(comparison.problems.count == (state == nil ? 0 : 1))
        #expect(comparison.problems.allSatisfy { $0.hasPrefix("activity \(Fixture.play): the picture in App Store Connect is") })
        #expect(comparison.picturesInProcessing == (["AWAITING_UPLOAD", "UPLOAD_COMPLETE"].contains(state) ? 1 : 0))
        #expect(!comparison.isSettled)
    }

    @Test("a leaderboard App Store Connect links to another activity is not taken from it")
    func linkedElsewhere() throws {
        // Given: such a leaderboard.
        let old = GameCenterEntry(id: "old",
                                  kind: .activity,
                                  vendorIdentifier: "com.example.game.activity.old",
                                  attributes: [:],
                                  links: [Fixture.other])
        let comparison = try Self.comparison(Self.remote(links: [GameCenterFixture.board], others: [old]))

        // When: the plan is made.
        let plan = GameCenterPlan(comparison: comparison)

        // Then: the other activity is named, and nothing is written.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.count == 1)
        #expect(plan.skipped
            .first?
            .contains("leaderboard \(Fixture.other) is linked to activity com.example.game.activity.old") == true)
    }

    @Test("a link App Store Connect may hold and did not give is not sent")
    func unreadLinks() throws {
        // Given: an activity that came with some of its links.
        let comparison = try Self.comparison(Self.remote(links: [GameCenterFixture.board], hasUnreadLinks: true))

        // When: the plan is made.
        let plan = GameCenterPlan(comparison: comparison)

        // Then: the one that is not known is told and left.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.count == 1)
        #expect(!comparison.isSettled)
    }

    @Test("a leaderboard that is not written is not linked")
    func unwrittenLeaderboard() throws {
        // Given: a file whose second leaderboard is archived, and an App Store Connect without it.
        let old = "\"activityProperties\" : { \"mode\" : \"level\" }, \"archived\" : false"
        let bundle = try Fixture.bundle([(old, old.replacingOccurrences(of: "false", with: "true"))])
        let remote = try Self.remote(links: [GameCenterFixture.board])
        let entries = remote.entries.filter { $0.vendorIdentifier != Fixture.other }

        // When: the plan is made.
        let plan = GameCenterPlan(comparison: GameCenterComparison(
            bundle: bundle,
            remote: GameCenterRemoteState(isEnabled: true, detailID: "detail", entries: entries)
        ))

        // Then: the leaderboard and its link are both named.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.count == 2)
        #expect(plan.skipped.last
            == "activity \(Fixture.play): leaderboard \(Fixture.other) is not written, so it is not linked, skipped")
    }
}
