//
//  GameCenterPlanExecutorTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore

/// Plans carried out against an App Store Connect in memory; nothing here reaches the network.
@Suite("Carrying out what game-center --apply writes")
struct GameCenterPlanExecutorTests {
    private typealias Fixture = GameCenterFixture

    /// Keeps the lines printed and the seconds waited, and waits none of them.
    ///
    /// Unchecked because the lock guards both arrays; `Mutex` needs a later macOS than the package's lowest.
    private final class Recorder: @unchecked Sendable {
        private let lock = NSLock()
        private var said: [String] = []
        private var waited: [Int] = []

        var lines: [String] {
            lock.withLock { said }
        }

        var waits: [Int] {
            lock.withLock { waited }
        }

        var patience: RequestPatience {
            RequestPatience(sleep: { self.wait($0) }, say: { self.say($0) })
        }

        func say(_ line: String) {
            lock.withLock { said.append(line) }
        }

        func wait(_ seconds: Int) {
            lock.withLock { waited.append(seconds) }
        }
    }

    private static func comparison(_ store: GameCenterFakeStore) async throws -> GameCenterComparison {
        let bundle = try Fixture.bundle()
        return try await GameCenterComparison(bundle: bundle, remote: .read(from: store, comparing: bundle))
    }

    /// Compares and writes, as one run of the command does.
    private static func run(_ store: GameCenterFakeStore,
                            recorder: Recorder = Recorder(),
                            sizes: [String: Int] = Fixture.pictures) async throws -> GameCenterWriteOutcome {
        let executor = GameCenterPlanExecutor(writer: store,
                                              patience: recorder.patience,
                                              pictureData: { Data(count: sizes[$0] ?? 0) },
                                              say: { recorder.say($0) })
        return try await executor.run(GameCenterPlan(comparison: comparison(store)))
    }

    @Test("an empty app ends up holding the whole file, and a second run writes nothing")
    func wholeRun() async throws {
        // Given: an app without Game Center, whose answers leave out the new version's id.
        let store = GameCenterFakeStore(hidesVersion: true)

        // When: the plan is carried out.
        let outcome = try await Self.run(store)

        // Then: every step was done, the version was asked for, and each picture took its three steps.
        #expect(outcome.stop == nil)
        #expect(outcome.done.count == 12)
        let calls = await store.calls
        #expect(calls.prefix(3) == ["enable", "create achievement \(Fixture.first)", "ask version"])
        #expect(calls.suffix(4) == ["create picture best.png", "send 60 bytes", "send 240 bytes", "mark sent"])
        #expect(try await Self.comparison(store).isSettled)

        // And: a second run finds nothing to do.
        #expect(try await Self.run(store).done.isEmpty)
        #expect(await store.calls.count == calls.count)
    }

    @Test("a refused write stops the run at once, and the next run writes only what is missing")
    func stopAndResume() async throws {
        // Given: an App Store Connect that refuses the sixth write, the second localization.
        let store = GameCenterFakeStore(refusals: [6: GameCenterFakeStore.Refusal()])

        // When: the plan is carried out.
        let outcome = try await Self.run(store)

        // Then: it stopped there, with nothing sent after, and the report tells what was done.
        let stop = try #require(outcome.stop)
        #expect(stop.error is GameCenterFakeStore.Refusal)
        #expect(await store.calls.count == 6)
        #expect(GameCenterWriteReport.stopped(at: stop.step, reason: "the reason", done: outcome.done) == [
            "✗ game-center: stopped at create localization: achievement \(Fixture.first), es-ES: the reason.",
            "Done before that:",
            "  enable Game Center                          1",
            "  create entry                                3",
            "  create localization                         1",
            "Run it again to go on: it compares again and writes only what is missing."
        ])

        // And: the next run creates no entry again and the three languages that are missing.
        let second = try await Self.run(store)
        #expect(second.stop == nil)
        let later = await store.calls.dropFirst(6)
        #expect(later.prefix(3) == ["create localization es-ES", "create localization en-GB", "create localization en-GB"])
        #expect(!later.contains { $0.hasPrefix("create achievement") || $0 == "enable" })
        #expect(try await Self.comparison(store).isSettled)
    }

    @Test("a picture whose bytes were refused is sent again as that same picture by the next run")
    func resumePicture() async throws {
        // Given: an App Store Connect that refuses the bytes of the first picture.
        let store = GameCenterFakeStore(refusals: [10: GameCenterFakeStore.Refusal()])
        let outcome = try await Self.run(store)
        #expect(outcome.stop?.step.kind == .sendPicture)
        #expect(await store.calls.suffix(2) == ["create picture first.png", "send 60 bytes"])

        // When: it is run again.
        let second = try await Self.run(store)

        // Then: that picture is asked for, not created, and all is there.
        #expect(second.stop == nil)
        #expect(second.done.count { $0.kind == .resumePicture } == 1)
        #expect(await store.calls.count { $0.hasPrefix("create picture") } == 4)
        #expect(await store.calls.contains("ask upload"))
        #expect(try await Self.comparison(store).isSettled)
    }

    @Test("a refusal for rate waits as long as it says, says so, and sends the same request again")
    func requestLimit() async throws {
        // Given: an App Store Connect at its limit for the second write, then again for its repetition.
        let store = GameCenterFakeStore(refusals: [
            2: RequestLimitError(retryAfterHeader: "7"), 3: RequestLimitError(retryAfterHeader: nil)
        ])
        let recorder = Recorder()

        // When: the plan is carried out.
        let outcome = try await Self.run(store, recorder: recorder)

        // Then: it waited what the answer said, then the default, and went on with nothing written twice.
        #expect(outcome.stop == nil)
        #expect(recorder.waits == [7, 60])
        #expect(recorder.lines.contains { $0.contains("429") && $0.contains("waiting 7 s") })
        #expect(await store.calls.count { $0 == "create achievement \(Fixture.first)" } == 3)
        #expect(try await Self.comparison(store).isSettled)
    }

    @Test("a limit that does not lift stops the run after an hour of waiting")
    func requestLimitForGood() async {
        // Given: a request that is refused every time, once for longer than an hour.
        let recorder = Recorder()

        // When/Then: the error comes out in the end.
        await #expect(throws: RequestLimitError.self) {
            try await recorder.patience.run { throw RequestLimitError(retryAfterHeader: "3000") }
        }
        #expect(recorder.waits == [3000, 600])
    }

    @Test("a picture file that changed since the check stops the run before a picture is created")
    func changedFile() async throws {
        // Given: a first picture with another size than the one compared.
        let store = GameCenterFakeStore()

        // When: the plan is carried out.
        let outcome = try await Self.run(store, sizes: ["en-GB/first.png": 80])

        // Then: it stops there, and no empty picture is left behind.
        #expect(outcome.stop?.error as? GameCenterWriteError
            == .pictureChanged(path: "en-GB/first.png", planned: 100, found: 80))
        #expect(await !store.calls.contains { $0.hasPrefix("create picture") })
    }

    @Test("a picture that failed processing makes the finished run a failure")
    func failedProcessing() async throws {
        // Given: an App Store Connect that cannot process what it gets.
        let store = GameCenterFakeStore(stateAfterSending: GameCenterPicture.failedState)

        // When: everything is written and read back.
        let outcome = try await Self.run(store)
        let result = try await Self.comparison(store)

        // Then: the writes are done and the result is no success, by the summary and by the last line.
        #expect(outcome.stop == nil)
        #expect(result.problems.count == 4)
        #expect(GameCenterWriteReport.problems(result, skipped: []) == [
            "✗ game-center: App Store Connect does not hold everything the file does."
        ])
    }

    @Test("reading back goes on while pictures are processed, no longer than the time given",
          arguments: [(600, 3, [10, 20]), (25, 9, [10, 15]), (0, 9, [])])
    func processing(timeout: Int, readings: Int, waits: [Int]) async throws {
        // Given: pictures that App Store Connect has and is processing, until the reading numbered `readings`.
        let processing = GameCenterFakeStore(stateAfterSending: GameCenterPicture.processingState)
        let done = GameCenterFakeStore()
        _ = try await Self.run(processing)
        _ = try await Self.run(done)
        let recorder = Recorder()
        var count = 0
        let compare = {
            count += 1
            return try await Self.comparison(count < readings ? processing : done)
        }

        // When: the result is read back.
        let result = try await GameCenterReadBack.settled(timeout: timeout,
                                                          sleep: { recorder.wait($0) },
                                                          say: { recorder.say($0) },
                                                          compare: compare)

        // Then: it waited that long, and pictures still in processing are told as such.
        #expect(recorder.waits == waits)
        #expect(result.isSettled == (count == readings))
        let problems = GameCenterWriteReport.problems(result, skipped: [])
        #expect(problems.contains { $0.contains("4 picture(s) were still being processed") } == !result.isSettled)
    }

    @Test("what was skipped makes a finished run a failure even with nothing else to say")
    func skipped() async throws {
        // Given: an App Store Connect that holds the file.
        let store = GameCenterFakeStore()
        _ = try await Self.run(store)
        let result = try await Self.comparison(store)

        // When/Then: the end is clean without a skipped thing and not with one.
        #expect(GameCenterWriteReport.problems(result, skipped: []).isEmpty)
        #expect(GameCenterWriteReport.problems(result, skipped: ["one"]).count == 1)
    }
}
