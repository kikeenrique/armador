//
//  RetiredEnvironmentKnobTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A source-level tripwire for the 2026-09-10 retirement of armador's `TEST_*` environment knobs
//  (owner rule: "env vars go always tied to hidden forgettable problems"). The behavioural tests
//  elsewhere pin what the OPTIONS do; this one pins that no code path reads the variables back,
//  because that is the regression a behavioural test cannot see — an `environment["TEST_…"]` added
//  beside an option would leave every existing assertion green while restoring the hidden knob.
//
//  It reads armador's own sources through `#filePath`, the same climb the repo's Replay support files
//  use, so it needs no bundle resources and no test-only copy of the tree.
//

import Foundation
import Testing

@Suite("Retired environment knobs")
struct RetiredEnvironmentKnobTests {
    /// The seven variables `armador test` read until 2026-09-10. The first three are now options of the
    /// same meaning (`--max-workers`, `--default-allowance`, `--max-allowance`); the four watchdog
    /// thresholds became options that day and were removed outright with the inactivity watchdog on
    /// 2026-09-26. All seven stay on this list: none may ever be read again.
    private static let retired = [
        "TEST_MAX_WORKERS",
        "TEST_DEFAULT_ALLOWANCE",
        "TEST_MAX_ALLOWANCE",
        "TEST_INACTIVITY_TIMEOUT",
        "TEST_INACTIVITY_BUILD_TIMEOUT",
        "TEST_INACTIVITY_COLLECTOR_TIMEOUT",
        "TEST_WALL_TIMEOUT"
    ]

    /// Variables armador used to READ from the ambient environment and re-export for the test process
    /// (`ReplayForwarding`, deleted 2026-09-10).
    ///
    /// `TEST_RUNNER_REPLAY_RECORD_MODE` is deliberately NOT on this list: it is the framework's own
    /// switch, and `--record-replays` sets it (``ReplayRecordMode``) — the thing that was wrong with
    /// forwarding was reading the *ambient* value, not writing the prefixed one. So the unprefixed names
    /// stay retired, which is what pins that a stray `REPLAY_RECORD_MODE=rewrite` in somebody's shell
    /// still cannot reach a run. `REPLAY_PLAYBACK_MODE` is gone outright, in both spellings; nothing in
    /// the repository ever read it.
    private static let retiredForwarding = [
        "REPLAY_RECORD_MODE",
        "REPLAY_PLAYBACK_MODE",
        "TEST_RUNNER_REPLAY_PLAYBACK_MODE"
    ]

    /// `Projects/tools/Armador/Sources`, climbed from this file: `…/Tests/ArmadorCoreTests/<this>`.
    private static var sourcesDirectory: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .appendingPathComponent("Sources")
    }

    /// Every `.swift` file under `directory`.
    ///
    /// The emptiness check lives HERE rather than in each caller (review finding 9.3):
    /// `noTestPrefixedEnvironmentRead` and `noReplayModeForwarding` copied the walk without it, so
    /// moving this file one directory deeper — or renaming `Sources` — made their loops iterate nothing
    /// and report green, disarming the very tripwires the suite exists to be.
    private static func swiftFiles(under directory: URL) throws -> [URL] {
        let files = FileManager.default
            .enumerator(at: directory, includingPropertiesForKeys: nil)?
            .compactMap { $0 as? URL }
            .filter { $0.pathExtension == "swift" } ?? []
        #expect(!files.isEmpty,
                "the #filePath climb must reach \(directory.lastPathComponent) and find Swift files there")
        return files
    }

    @Test("no armador source carries a retired TEST_* knob as a string literal")
    func noRetiredKnobIsALiteral() throws {
        // Given: every Swift file under `Projects/tools/Armador/Sources`. A quoted name is the ONLY
        // shape in which one of these can still be live code — an environment key, a `setenv`, or a
        // help string. Prose is deliberately allowed: the header notes recording WHICH variable each
        // option replaced are what make the retirement legible to the next reader.
        let sources = try Self.swiftFiles(under: Self.sourcesDirectory)

        // When: each is searched for the seven retired names in quotes.
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            for name in Self.retired {
                // Then: not one appears, so no code path can read or export the knob again.
                #expect(!text.contains("\"\(name)\""),
                        "\(file.lastPathComponent) still carries \(name) as a string literal")
            }
        }
    }

    @Test("no armador source reads ANY TEST_-prefixed variable out of the environment")
    func noTestPrefixedEnvironmentRead() throws {
        // Given: the same sources. `TEST_RUNNER_`-prefixed variables armador *writes* are fine — they
        // are how xcodebuild injects into a simulator test process — so this pins the READ side only.
        let sources = try Self.swiftFiles(under: Self.sourcesDirectory)

        // When/Then: no subscript of an environment dictionary keys off a `TEST_` name.
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            #expect(!text.contains("environment[\"TEST_"),
                    "\(file.lastPathComponent) reads a TEST_ variable from the environment")
        }
    }

    @Test("armador no longer forwards Replay's modes from the ambient environment")
    func noReplayModeForwarding() throws {
        // Given: the same sources, after `ReplayForwarding` was deleted.
        let sources = try Self.swiftFiles(under: Self.sourcesDirectory)

        // When/Then: none of the three forwarding names survives as a literal. Armador derives Replay's
        // record mode from `--record-replays` and from nothing else, so a stray
        // `REPLAY_RECORD_MODE=rewrite` in a shell cannot reach a run — which matters here more than
        // anywhere: `rewrite` would overwrite dated outage fixtures that cannot be recreated.
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            for name in Self.retiredForwarding {
                #expect(!text.contains("\"\(name)\""),
                        "\(file.lastPathComponent) still carries \(name) as a string literal")
            }
        }
    }
}
