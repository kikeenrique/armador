//
//  GameCenterComparisonTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

@Suite("The Game Center resources file against App Store Connect")
struct GameCenterComparisonTests {
    private typealias Fixture = GameCenterFixture

    /// App Store Connect as a test sets it, with a record of the versions whose localizations were asked for.
    private actor FakeReader: GameCenterRemoteReader {
        private(set) var askedVersions: [String] = []
        private let record: GameCenterRemoteDetail?
        private let stored: [GameCenterEntry]

        init(detail: GameCenterRemoteDetail?, entries: [GameCenterEntry] = []) {
            record = detail
            stored = entries
        }

        func detail() -> GameCenterRemoteDetail? {
            record
        }

        func entries(of kind: GameCenterKind, detailID _: String) -> [GameCenterEntry] {
            stored.filter { $0.kind == kind }.map { $0.with(localizations: []) }
        }

        func localizations(of kind: GameCenterKind, versionID: String) -> [GameCenterLocalization] {
            askedVersions.append(versionID)
            return stored.first { $0.kind == kind && $0.version?.id == versionID }?.localizations ?? []
        }

        func defaultPicture(versionID: String) -> GameCenterPicture? {
            stored.first { $0.version?.id == versionID }?.picture
        }
    }

    private func comparison(bundle: GameCenterBundle? = nil,
                            detail: GameCenterRemoteDetail? = GameCenterRemoteDetail(id: "detail"),
                            entries: [GameCenterEntry]) async throws -> GameCenterComparison {
        let bundle = try bundle ?? Fixture.bundle()
        let reader = FakeReader(detail: detail, entries: entries)
        return try await GameCenterComparison(bundle: bundle, remote: .read(from: reader, comparing: bundle))
    }

    @Test("the same on both sides is unchanged, a null or empty value matching an absent one")
    func unchanged() async throws {
        // Given: App Store Connect holding the file's content, without the attributes the file holds empty.
        let entries = try Fixture.remoteEntries().map { entry in
            GameCenterEntry(kind: entry.kind,
                            vendorIdentifier: entry.vendorIdentifier,
                            attributes: entry.attributes.filter { !$0.value.isEmpty },
                            localizations: entry.localizations,
                            version: entry.version)
        }

        // When: they are compared.
        let comparison = try await comparison(entries: entries)

        // Then: nothing is told but the counts.
        #expect(comparison.entries.allSatisfy { $0.isUnchanged })
        #expect(GameCenterReport.details(comparison).isEmpty)
        #expect(GameCenterReport.summary(comparison) == [
            "achievements   2 unchanged",
            "leaderboards   1 unchanged",
            "localizations  4 unchanged",
            "pictures       4 unchanged"
        ])
    }

    @Test("without Game Center everything is new, and enabling it is named as the first write")
    func notEnabled() async throws {
        // Given/When: an app with no Game Center record.
        let comparison = try await comparison(detail: nil, entries: [])

        // Then: the summary says so, and each new entry takes one line.
        #expect(GameCenterReport.summary(comparison) == [
            "Game Center is not enabled for the app in App Store Connect: enabling it would be the first write, "
                + "and everything in the file is new.",
            "achievements   2 new",
            "leaderboards   1 new",
            "localizations  4 new",
            "pictures       4 new"
        ])
        #expect(GameCenterReport.details(comparison) == [
            "+ achievement \(Fixture.first): new, 2 localization(s), 2 picture(s)",
            "+ achievement \(Fixture.second): new, 1 localization(s), 1 picture(s)",
            "+ leaderboard \(Fixture.board): new, 1 localization(s), 1 picture(s)"
        ])
    }

    @Test("differences are told by entry, language and picture, old then new")
    func changed() async throws {
        // Given: App Store Connect with other points, another name, one language fewer and one more, a
        // picture of another size and one whose processing failed.
        var entries = try Fixture.remoteEntries()
        let first = entries[0]
        let english = first.localizations[0]
        entries[0] = GameCenterEntry(
            kind: .achievement,
            vendorIdentifier: Fixture.first,
            attributes: first.attributes.merging(["points": .number(25)]) { $1 },
            localizations: [
                GameCenterLocalization(locale: "en-GB",
                                       attributes: english.attributes.merging(["name": .text("Winner")]) { $1 },
                                       picture: GameCenterPicture(fileSize: 90, deliveryState: "COMPLETE")),
                GameCenterLocalization(locale: "it", attributes: english.attributes)
            ],
            version: GameCenterEntryVersion(id: "v2", number: 2, state: "PREPARE_FOR_SUBMISSION")
        )
        let board = entries[2]
        entries[2] = board.with(localizations: [
            GameCenterLocalization(locale: "en-GB",
                                   attributes: board.localizations[0].attributes,
                                   picture: GameCenterPicture(fileSize: 300, deliveryState: "FAILED"))
        ])

        // When: they are compared.
        let comparison = try await comparison(entries: entries)

        // Then: the counts, the failed picture as a problem, and the details.
        #expect(GameCenterReport.summary(comparison) == [
            "achievements   1 changed, 1 unchanged",
            "leaderboards   1 unchanged",
            "localizations  1 new, 1 changed, 2 unchanged, 1 only in App Store Connect",
            "pictures       1 new, 1 changed, 2 unchanged",
            "✗ leaderboard \(Fixture.board), en-GB: the picture in App Store Connect is FAILED, not COMPLETE: "
                + "delete it there, then --apply sends it again"
        ])
        #expect(GameCenterComparison.pictureAdvice(state: "AWAITING_UPLOAD") == "the next --apply sends its bytes")
        #expect(GameCenterComparison.pictureAdvice(state: "UPLOAD_COMPLETE") == "App Store Connect is still processing it")
        #expect(GameCenterComparison.pictureAdvice(state: "A_STATE_TO_COME") == nil)
        #expect(GameCenterReport.details(comparison) == [
            "~ achievement \(Fixture.first): changed, version 2 PREPARE_FOR_SUBMISSION",
            "    points: 25 → 5",
            "    ~ en-GB: changed; name: \"Winner\" → \"First win\"; picture changed (90 → 100 bytes)",
            "    + es-ES: new; picture new",
            "    ? it: only in App Store Connect",
            "= leaderboard \(Fixture.board): attributes unchanged, version 1 LIVE",
            "    = en-GB: unchanged; picture same size, content not compared; ✗ picture FAILED in App Store Connect"
        ])
    }

    @Test("an entry only App Store Connect has is told, and its localizations are not asked for")
    func onlyRemote() async throws {
        // Given: an entry the file does not hold.
        let bundle = try Fixture.bundle()
        let extra = GameCenterEntry(kind: .leaderboard,
                                    vendorIdentifier: "com.example.game.leaderboard.old",
                                    attributes: [:],
                                    version: GameCenterEntryVersion(id: "old", number: 1, state: "LIVE"))
        let reader = try FakeReader(detail: GameCenterRemoteDetail(id: "detail"), entries: Fixture.remoteEntries() + [extra])

        // When: App Store Connect is read and compared.
        let remote = try await GameCenterRemoteState.read(from: reader, comparing: bundle)
        let comparison = GameCenterComparison(bundle: bundle, remote: remote)

        // Then: it is one line, and cost no request.
        #expect(GameCenterReport.details(comparison) == [
            "? leaderboard com.example.game.leaderboard.old: only in App Store Connect, version 1 LIVE"
        ])
        #expect(await reader.askedVersions.count == bundle.entries.count)
        #expect(await !reader.askedVersions.contains("old"))
    }

    @Test("an entry only the first version of the interface lists is never called new")
    func firstInterfaceOnly() async throws {
        // Given: the second list without the first achievement, which the first list has, in a group.
        let detail = GameCenterRemoteDetail(id: "detail",
                                            isInGroup: true,
                                            firstInterfaceIdentifiers: [.achievement: [Fixture.first, Fixture.second]])

        // When: they are compared.
        let comparison = try await comparison(detail: detail, entries: Array(Fixture.remoteEntries().dropFirst()))

        // Then: it is present and not compared, and the group is noted.
        #expect(comparison.entries[0].difference == .notCompared)
        #expect(comparison.notes.count == 1)
        #expect(GameCenterReport.summary(comparison)[0] == "achievements   1 unchanged, 1 present, content not compared")
    }

    @Test("an attribute the file does not hold is not compared")
    func absentAttribute() async throws {
        // Given: a file without the visibility App Store Connect holds.
        let bundle = try Fixture.bundle([",\n        \"visibility\" : \"SHOW_FOR_ALL\"": ""])

        // When/Then: nothing differs.
        let comparison = try await comparison(bundle: bundle, entries: Fixture.remoteEntries())
        #expect(comparison.entries.allSatisfy { $0.isUnchanged })
    }

    @Test("verbose shows what is unchanged and each language of a new entry")
    func verbose() async throws {
        // Given: App Store Connect without the first achievement.
        let comparison = try await comparison(entries: Array(Fixture.remoteEntries().dropFirst()))

        // When: the details are asked for whole.
        let details = GameCenterReport.details(comparison, verbose: true)

        // Then: the new entry's languages and the unchanged entries are there.
        #expect(details.contains("    + es-ES: new; picture new"))
        #expect(details.contains("= achievement \(Fixture.second): attributes unchanged, version 1 LIVE"))
    }

    @Test("verbose shows every value a new entry and a new language are written with")
    func verboseValues() async throws {
        // Given: App Store Connect with the first achievement in English alone and no leaderboard, and a file
        // whose leaderboard starts over and has a long description.
        let long = String(repeating: "long ", count: 20)
        let bundle = try Fixture.bundle([
            "\"scoreRangeEnd\" : null, \"scoreRangeStart\" : null":
                "\"scoreRangeEnd\" : 100, \"scoreRangeStart\" : 0, \"recurrenceDuration\" : \"P1D\", "
                + "\"recurrenceRule\" : \"FREQ=DAILY\", \"recurrenceStartDate\" : \"2030-01-02T03:04:05Z\"",
            "The best score": long
        ])
        let entries = try Fixture.remoteEntries()
        let english = entries[0].with(localizations: [entries[0].localizations[0]])
        let comparison = try await comparison(bundle: bundle, entries: [english, entries[1]])

        // When: the details are asked for whole, and as they are without it.
        let verbose = GameCenterReport.details(comparison, verbose: true)
        let plain = GameCenterReport.details(comparison)

        // Then: each value is a line, a long text cut and an empty one left out, with the picture's pixels.
        #expect(verbose == [
            "= achievement \(Fixture.first): attributes unchanged, version 1 LIVE",
            "    = en-GB: unchanged; picture same size, content not compared",
            "    + es-ES: new; picture new",
            "        afterEarnedDescription: \"Ganaste una partida\"",
            "        beforeEarnedDescription: \"Gana una partida\"",
            "        name: \"Primera victoria\"",
            "        picture: en-GB/first.png, 1024 × 1024 pixels",
            "= achievement \(Fixture.second): attributes unchanged, version 1 LIVE",
            "    = en-GB: unchanged; picture same size, content not compared",
            "+ leaderboard \(Fixture.board): new, 1 localization(s), 1 picture(s)",
            "    defaultFormatter: \"INTEGER\"",
            "    recurrenceDuration: \"P1D\"",
            "    recurrenceRule: \"FREQ=DAILY\"",
            "    recurrenceStartDate: \"2030-01-02T03:04:05Z\"",
            "    referenceName: \"Best\"",
            "    scoreRangeEnd: 100",
            "    scoreRangeStart: 0",
            "    scoreSortType: \"DESC\"",
            "    submissionType: \"BEST_SCORE\"",
            "    visibility: \"SHOW_FOR_ALL\"",
            "    + en-GB: new; picture new",
            "        description: \"\(long.prefix(59))…\"",
            "        formatterOverride: \"INTEGER\"",
            "        formatterSuffix: \"points\"",
            "        formatterSuffixSingular: \"point\"",
            "        name: \"Best\"",
            "        picture: en-GB/best.png, 1024 × 1024 pixels"
        ])
        #expect(plain == [
            "= achievement \(Fixture.first): attributes unchanged, version 1 LIVE",
            "    + es-ES: new; picture new",
            "+ leaderboard \(Fixture.board): new, 1 localization(s), 1 picture(s)"
        ])
    }

    @Test("a new achievement's points and flags are shown before it is written")
    func verboseAchievement() async throws {
        // Given: App Store Connect without the second achievement.
        let entries = try Fixture.remoteEntries()
        let comparison = try await comparison(entries: [entries[0], entries[2]])

        // When/Then: its values follow its heading.
        let details = GameCenterReport.details(comparison, verbose: true)
        let heading = try #require(details.firstIndex { $0.hasPrefix("+ achievement \(Fixture.second)") })
        #expect(details.dropFirst(heading + 1).prefix(4) == [
            "    points: 10", "    referenceName: \"Second\"", "    repeatable: false", "    showBeforeEarned: true"
        ])
    }

    @Test("the question of --apply is preceded by a line on --verbose")
    func question() {
        // Given/When: what the terminal shows.
        let lines = GameCenterWriteReport.question.split(separator: "\n")

        // Then: the option is named in the line above the question.
        #expect(lines.count == 2)
        #expect(lines.first == "--verbose shows every value to be written, a long text cut.")
        #expect(lines.last?.hasSuffix("Type yes to go on: ") == true)
    }

    @Test("one number or moment written two ways is one value, and two are two", arguments: [
        (GameCenterValue.text("100"), GameCenterValue.number(100), GameCenterValue.Shape.number, true),
        (.text("9000000000000000001"), .text("9000000000000000002"), .number, false),
        (.text("2030-01-02T03:04:05Z"), .text("2030-01-02T04:04:05.000+01:00"), .date, true),
        (.text("10"), .text("10.0"), .text, false)
    ])
    func normalizing(left: GameCenterValue, right: GameCenterValue, shape: GameCenterValue.Shape, same: Bool) {
        // Given/When: both sides read as the attribute's shape.
        let matches = left.normalized(as: shape).matches(right.normalized(as: shape))

        // Then: only the writing is ignored.
        #expect(matches == same)
    }

    @Test("a failed read names the status and that nothing was written", arguments: [
        (429, "429"), (503, "503"), (403, "role"), (nil, "could not be read")
    ] as [(Int?, String)])
    func readFailure(status: Int?, part: String) {
        // Given/When: the line for an answer.
        let line = GameCenterReadFailure.line(status: status, detail: "the reason")

        // Then: what happened, why, and that nothing changed.
        #expect(line.contains(part))
        #expect(line.hasSuffix("(the reason). Nothing was written."))
    }

    @Test("only a GET request is let through and counted")
    func readOnlyLog() async throws {
        // Given: two reads.
        let log = ReadOnlyRequestLog()
        try await log.admit(method: "GET")
        try await log.admit(method: "GET")

        // When: anything else is tried.
        for method in ["POST", "PATCH", "PUT", "DELETE", nil] {
            await #expect(throws: ReadOnlyRequestError.self) { try await log.admit(method: method) }
        }

        // Then: it is refused, and the count is the reads'.
        #expect(await log.count == 2)
        #expect(await GameCenterReport.closing(requests: log.count)
            == "2 GET requests sent to App Store Connect; nothing was written.")
    }
}
