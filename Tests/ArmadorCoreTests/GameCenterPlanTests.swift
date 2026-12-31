//
//  GameCenterPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("What game-center --apply writes, from the comparison")
struct GameCenterPlanTests {
    private typealias Fixture = GameCenterFixture

    private static let editable = "PREPARE_FOR_SUBMISSION"

    /// App Store Connect holding the fixture, each entry's version in `state` and each part with an id.
    private static func stored(state: String = editable) throws -> [GameCenterEntry] {
        try Fixture.remoteEntries().map { entry in
            GameCenterEntry(id: "entry-\(entry.vendorIdentifier)",
                            kind: entry.kind,
                            vendorIdentifier: entry.vendorIdentifier,
                            attributes: entry.attributes,
                            localizations: entry.localizations.map { localization in
                                GameCenterLocalization(id: "text-\(localization.locale)",
                                                       locale: localization.locale,
                                                       attributes: localization.attributes,
                                                       picture: picture(size: localization.picture?.fileSize, "COMPLETE"))
                            },
                            version: GameCenterEntryVersion(id: "version", number: 1, state: state))
        }
    }

    private static func picture(size: Int?, _ state: String) -> GameCenterPicture {
        GameCenterPicture(id: "picture", fileSize: size, deliveryState: state)
    }

    private static func plan(_ entries: [GameCenterEntry], bundle: GameCenterBundle? = nil) throws -> GameCenterPlan {
        try GameCenterPlan(comparison: GameCenterComparison(
            bundle: bundle ?? Fixture.bundle(),
            remote: GameCenterRemoteState(isEnabled: true, detailID: "detail", entries: entries)
        ))
    }

    /// The first achievement of `entries` with its first language changed by `change`.
    private static func changingEnglish(of entries: [GameCenterEntry],
                                        picture: GameCenterPicture? = nil,
                                        texts: [String: GameCenterValue] = [:]) -> [GameCenterEntry] {
        var entries = entries
        var localizations = entries[0].localizations
        localizations[0] = GameCenterLocalization(id: localizations[0].id,
                                                  locale: localizations[0].locale,
                                                  attributes: localizations[0].attributes.merging(texts) { $1 },
                                                  picture: picture ?? localizations[0].picture)
        entries[0] = entries[0].with(localizations: localizations)
        return entries
    }

    @Test("with the same on both sides there is nothing to write, in whatever state the entries are",
          arguments: [editable, "LIVE"])
    func nothing(state: String) throws {
        // Given/When: App Store Connect holding the file.
        let plan = try Self.plan(Self.stored(state: state))

        // Then: no step and nothing skipped.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.isEmpty)
    }

    @Test("for an app without Game Center everything is written, each step after what it needs")
    func everything() throws {
        // Given/When: an app with no record.
        let plan = try GameCenterPlan(comparison: GameCenterComparison(bundle: Fixture.bundle(), remote: .disabled))

        // Then: the record, the entries, the languages, the pictures; one file serving two languages is
        // sent for each.
        #expect(plan.steps.map(\.description) == [
            "enable Game Center",
            "create entry: achievement \(Fixture.first)",
            "create entry: achievement \(Fixture.second)",
            "create entry: leaderboard \(Fixture.board)",
            "create localization: achievement \(Fixture.first), en-GB",
            "create localization: achievement \(Fixture.first), es-ES",
            "create localization: achievement \(Fixture.second), en-GB",
            "create localization: leaderboard \(Fixture.board), en-GB",
            "send picture: achievement \(Fixture.first), en-GB",
            "send picture: achievement \(Fixture.first), es-ES",
            "send picture: achievement \(Fixture.second), en-GB",
            "send picture: leaderboard \(Fixture.board), en-GB"
        ])
        // And: a new entry is created with what the file sets, less what a create request does not take.
        guard case let .createEntry(_, attributes) = plan.steps[3] else {
            Issue.record("the leaderboard is not created")
            return
        }
        #expect(Set(attributes.keys) == [
            "defaultFormatter", "referenceName", "scoreSortType", "submissionType", "visibility"
        ])
    }

    @Test("a changed attribute, a changed text and a new language are one step each, and another picture is skipped")
    func changes() throws {
        // Given: other points, another name and a picture of another size, and an entry without a language.
        var entries = try Self.changingEnglish(of: Self.stored(),
                                               picture: Self.picture(size: 90, "COMPLETE"),
                                               texts: ["name": .text("Winner")])
        entries[0] = GameCenterEntry(id: entries[0].id,
                                     kind: .achievement,
                                     vendorIdentifier: Fixture.first,
                                     attributes: entries[0].attributes.merging(["points": .number(25)]) { $1 },
                                     localizations: [entries[0].localizations[0]],
                                     version: entries[0].version)

        // When: the plan is made.
        let plan = try Self.plan(entries)

        // Then: only what differs is in it, and the picture that is there already is named and left.
        let entry = GameCenterPlace(kind: .achievement, vendorIdentifier: Fixture.first)
        let english = GameCenterPlace(kind: .achievement, vendorIdentifier: Fixture.first, locale: "en-GB")
        let spanish = GameCenterPlace(kind: .achievement, vendorIdentifier: Fixture.first, locale: "es-ES")
        let file = GameCenterPictureFile(path: "en-GB/first.png", size: 100)
        #expect(plan.steps == [
            .updateEntry(entry, ["points": .number(5)]),
            .createLocalization(spanish, [
                "name": .text("Primera victoria"), "beforeEarnedDescription": .text("Gana una partida"),
                "afterEarnedDescription": .text("Ganaste una partida")
            ]),
            .updateLocalization(english, ["name": .text("First win")]),
            .sendPicture(spanish, file)
        ])
        #expect(plan.skipped == [
            "achievement \(Fixture.first), en-GB: its picture has another size (90 bytes, the file's 100) and armador "
                + "deletes nothing: delete it in App Store Connect and run this again, skipped"
        ])
    }

    @Test("an entry whose newest version is not in preparation is skipped whole, its languages and pictures too",
          arguments: ["LIVE", "WAITING_FOR_REVIEW", "READY_FOR_REVIEW", "REJECTED", "A_STATE_TO_COME"])
    func notEditable(state: String) throws {
        // Given: another name and another picture under such a version.
        let entries = try Self.changingEnglish(of: Self.stored(state: state),
                                               picture: Self.picture(size: 90, "COMPLETE"),
                                               texts: ["name": .text("Winner")])

        // When: the plan is made.
        let plan = try Self.plan(entries)

        // Then: nothing is written, and one line says why.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped == ["achievement \(Fixture.first): needs a new version, skipped (version 1 is \(state))"])
    }

    @Test("a picture still waiting for its bytes is sent again as that same picture")
    func waitingPicture() throws {
        // Given: a picture that was created with the file's size and never sent.
        let entries = try Self.changingEnglish(of: Self.stored(), picture: Self.picture(size: 100, "AWAITING_UPLOAD"))

        // When: the plan is made.
        let plan = try Self.plan(entries)

        // Then: its bytes are sent, and no picture is created.
        #expect(plan.steps.map(\.kind) == [.resumePicture])
    }

    @Test("a waiting picture of another size cannot take the file's bytes, so it is skipped too")
    func waitingPictureOfAnotherSize() throws {
        // Given: a picture that waits for 90 bytes where the file has 100.
        let entries = try Self.changingEnglish(of: Self.stored(), picture: Self.picture(size: 90, "AWAITING_UPLOAD"))

        // When: the plan is made.
        let plan = try Self.plan(entries)

        // Then: nothing is written for it, and one line says what to do.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.count == 1)
    }

    @Test("a picture that failed processing is named and left, since only deleting it would help")
    func failedPicture() throws {
        // Given: such a picture.
        let entries = try Self.changingEnglish(of: Self.stored(), picture: Self.picture(size: 100, "FAILED"))

        // When: the plan is made.
        let plan = try Self.plan(entries)

        // Then: no step, and one line.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.count == 1)
        #expect(plan.skipped[0].contains("delete it in App Store Connect"))
    }

    @Test("archiving is written in neither direction, nor by creating an entry the file has archived")
    func archived() throws {
        // Given: a file whose first two achievements are archived; App Store Connect has the first, not archived.
        let bundle = try Fixture.bundle(["\"archived\" : false, \"points\"": "\"archived\" : true, \"points\""])
        let entries = try Self.stored().filter { $0.vendorIdentifier != Fixture.second }

        // When: the plan is made.
        let plan = try Self.plan(entries, bundle: bundle)

        // Then: no step at all, and both are named.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.count == 2)
        #expect(plan.skipped.allSatisfy { $0.contains("archive") })
    }

    @Test("a value the file has emptied is named, since a request cannot clear one")
    func emptied() throws {
        // Given: a leaderboard with a range the file does not set.
        var entries = try Self.stored()
        let board = entries[2]
        entries[2] = GameCenterEntry(id: board.id,
                                     kind: board.kind,
                                     vendorIdentifier: board.vendorIdentifier,
                                     attributes: board.attributes.merging(["scoreRangeEnd": .number(9)]) { $1 },
                                     localizations: board.localizations,
                                     version: board.version)

        // When: the plan is made.
        let plan = try Self.plan(entries)

        // Then: it is told and not written.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped == [
            "leaderboard \(Fixture.board): scoreRangeEnd is empty in the file, and armador cannot clear a value, skipped"
        ])
    }

    @Test("other activity properties of a leaderboard in preparation are told and written")
    func activityProperties() throws {
        // Given: a file whose leaderboard gives the activity a mode, which App Store Connect does not hold.
        let old = "\"activityProperties\" : { }, \"archived\" : false, \"defaultFormatter\""
        let bundle = try Fixture.bundle([old: old.replacingOccurrences(of: "{ }", with: "{ \"mode\" : \"level\" }")])
        let entries = try Self.stored()

        // When: the two are compared and the plan is made.
        let comparison = GameCenterComparison(bundle: bundle, remote: GameCenterRemoteState(isEnabled: true, entries: entries))
        let plan = GameCenterPlan(comparison: comparison)

        // Then: the difference is shown, and it is the one thing written.
        let board = GameCenterPlace(kind: .leaderboard, vendorIdentifier: Fixture.board)
        #expect(comparison.entries[2].changes == ["activityProperties: none → {mode: level}"])
        #expect(plan.steps == [.updateEntry(board, ["activityProperties": .properties(["mode": "level"])])])
        #expect(plan.skipped.isEmpty)
    }

    @Test("what only App Store Connect has is not in the plan, and does not keep the result from being complete")
    func onlyRemote() throws {
        // Given: an entry and a language the file does not hold.
        var entries = try Self.stored()
        entries[0] = entries[0].with(localizations: entries[0].localizations
            + [GameCenterLocalization(id: "it", locale: "it", attributes: ["name": .text("Prima")])])
        entries.append(GameCenterEntry(id: "old", kind: .leaderboard, vendorIdentifier: "com.example.game.old", attributes: [:]))

        // When: they are compared.
        let comparison = try GameCenterComparison(bundle: Fixture.bundle(),
                                                  remote: GameCenterRemoteState(isEnabled: true, entries: entries))

        // Then: nothing is written, nothing counts as skipped, and the result is complete.
        let plan = GameCenterPlan(comparison: comparison)
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped.isEmpty)
        #expect(comparison.isSettled)
    }

    @Test("an entry only the first version of the interface lists is skipped, never created")
    func notCompared() throws {
        // Given: App Store Connect with the first achievement in that list alone.
        let remote = try GameCenterRemoteState(isEnabled: true,
                                               entries: Array(Self.stored().dropFirst()),
                                               unreadIdentifiers: [.achievement: [Fixture.first]])

        // When: the plan is made.
        let plan = try GameCenterPlan(comparison: GameCenterComparison(bundle: Fixture.bundle(), remote: remote))

        // Then: no step, one line.
        #expect(plan.steps.isEmpty)
        #expect(plan.skipped == ["achievement \(Fixture.first): present in App Store Connect and not compared, skipped"])
    }

    @Test("the plan is printed with the app, a count for each kind of step and what is skipped")
    func report() throws {
        // Given: an app without the second achievement, and the first one live with another name.
        let entries = try Self.changingEnglish(of: Self.stored(state: "LIVE"), texts: ["name": .text("Winner")])
            .filter { $0.vendorIdentifier != Fixture.second }

        // When: the plan is worded.
        let lines = try GameCenterWriteReport.lines(Self.plan(entries), appID: "1000000001", bundleID: "com.example.game")

        // Then: all of it is there.
        #expect(lines == [
            "Plan for the app 1000000001 (com.example.game) in App Store Connect:",
            "  create entry                                1",
            "  create localization                         1",
            "  send picture                                1",
            "✗ achievement \(Fixture.first): needs a new version, skipped (version 1 is LIVE)"
        ])
    }

    @Test("only yes goes on", arguments: [
        ("yes\n", true), (" YES \n", true), ("y\n", false), ("\n", false), ("no\n", false), (nil, false)
    ] as [(String?, Bool)])
    func answer(typed: String?, goesOn: Bool) {
        // Given/When/Then: what is typed to the question.
        #expect(GameCenterWriteReport.isYes(typed) == goesOn)
    }
}
