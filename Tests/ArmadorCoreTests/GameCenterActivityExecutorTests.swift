//
//  GameCenterActivityExecutorTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Plans with an activity carried out against an App Store Connect in memory; nothing here reaches the network.
@Suite("Carrying out what game-center --apply writes of an activity")
struct GameCenterActivityExecutorTests {
    private typealias Fixture = GameCenterActivityFixture

    private static func comparison(_ store: GameCenterFakeStore) async throws -> GameCenterComparison {
        let bundle = try Fixture.bundle()
        return try await GameCenterComparison(bundle: bundle, remote: .read(from: store, comparing: bundle))
    }

    /// Compares and writes, as one run of the command does.
    private static func run(_ store: GameCenterFakeStore) async throws -> GameCenterWriteOutcome {
        let executor = GameCenterPlanExecutor(writer: store,
                                              patience: RequestPatience(sleep: { _ in }, say: { _ in }),
                                              pictureData: { Data(count: Fixture.pictures[$0] ?? 0) },
                                              say: { _ in })
        return try await executor.run(GameCenterPlan(comparison: comparison(store)))
    }

    @Test("an activity is created with its version, texts, picture and links, and a second run writes nothing", arguments: [
        (false, false, []), (true, false, ["ask version"]), (true, true, ["ask version", "create version"])
    ])
    func wholeRun(hidesVersion: Bool, hasNoVersion: Bool, asked: [String]) async throws {
        // Given: an app without Game Center, whose answer may leave out the version, or that makes none.
        let store = GameCenterFakeStore(hidesVersion: hidesVersion, leavesActivityWithoutVersion: hasNoVersion)

        // When: the plan is carried out.
        let outcome = try await Self.run(store)

        // Then: the version was found or made, and the picture and the links came last.
        #expect(outcome.stop == nil)
        let calls = await store.calls
        let created = try #require(calls.firstIndex(of: "create activity \(Fixture.play)"))
        #expect(Array(calls[(created + 1)...].prefix(asked.count)) == asked)
        #expect(calls.count { $0 == "create version" } == (hasNoVersion ? 1 : 0))
        #expect(calls.suffix(5) == [
            "create default picture \(Fixture.picturePath)", "send 60 bytes", "send 340 bytes", "mark sent", "link 2"
        ])
        #expect(try await Self.comparison(store).isSettled)

        // And: a second run finds nothing to do.
        #expect(try await Self.run(store).done.isEmpty)
        #expect(await store.calls.count == calls.count)
    }

    @Test("a creation of an activity's part that times out is not sent again, and the next run finds what it made", arguments: [
        ("create activity \(GameCenterActivityFixture.play)", "activity \(GameCenterActivityFixture.play)"),
        ("create default picture \(GameCenterActivityFixture.picturePath)",
         "the picture of activity \(GameCenterActivityFixture.play)"),
        ("link 2", "the links of activity \(GameCenterActivityFixture.play) to leaderboards")
    ])
    func creationTimesOut(call: String, subject: String) async throws {
        // Given: the number of that call in a whole run, and an App Store Connect whose answer to it is lost.
        let whole = GameCenterFakeStore()
        _ = try await Self.run(whole)
        let number = try await #require(whole.calls.firstIndex(of: call)) + 1
        let store = GameCenterFakeStore(lostAnswers: [number: URLError(.timedOut)])

        // When: the plan is carried out.
        let outcome = try await Self.run(store)

        // Then: it stopped there, and says that the creation may have happened.
        #expect(await store.calls.count == number)
        #expect((outcome.stop?.error as? UnconfirmedCreationError)?.request == NamedRequest(.post, subject))

        // And: the next run makes nothing twice and ends with everything there.
        #expect(try await Self.run(store).stop == nil)
        #expect(await store.calls.count { $0 == call } == 1)
        #expect(try await Self.comparison(store).isSettled)
    }

    @Test("links that never arrived are sent by the next run, and nothing else")
    func linksNeverArrive() async throws {
        // Given: an App Store Connect that never got the links.
        let whole = GameCenterFakeStore()
        _ = try await Self.run(whole)
        let count = await whole.calls.count
        let store = GameCenterFakeStore(refusals: [count: URLError(.timedOut)])

        // When: the plan is carried out twice.
        let first = try await Self.run(store)
        let second = try await Self.run(store)

        // Then: the first run stopped at them, and they are all the second one did.
        #expect(first.stop?.step.kind == .linkLeaderboards)
        #expect(second.done.map(\.kind) == [.linkLeaderboards])
        #expect(try await Self.comparison(store).isSettled)
    }

    @Test("a file without an activity asks App Store Connect about none")
    func withoutActivity() async throws {
        // Given: an App Store Connect with an activity, and a file that holds none.
        let store = GameCenterFakeStore()
        _ = try await Self.run(store)
        let bundle = try GameCenterFixture.bundle()

        // When: the two are compared.
        let comparison = try await GameCenterComparison(bundle: bundle, remote: .read(from: store, comparing: bundle))

        // Then: the activity is not read, and no line speaks of one.
        #expect(!comparison.entries.contains { $0.kind == .activity })
        #expect(!GameCenterReport.summary(comparison).contains { $0.hasPrefix("activities") || $0.hasPrefix("links") })
    }
}
