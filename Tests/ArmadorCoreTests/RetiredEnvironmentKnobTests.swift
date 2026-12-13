//
//  RetiredEnvironmentKnobTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing

/// A source-level tripwire: armador's test switches are options, never environment variables
/// (`specs/build-and-commands.md` § *`armador test` — options, banner, exit codes*).
///
/// The behavioural tests pin what the options do; this one pins that no code path reads a retired
/// variable back, the regression a behavioural test cannot see — an `environment["TEST_…"]` beside an
/// option leaves every assertion green while restoring the hidden knob. It reads armador's own sources
/// through `#filePath`, so it needs no bundle resources.
@Suite("Retired environment knobs")
struct RetiredEnvironmentKnobTests {
    /// Variables `armador test` must never read. The first three are options of the same meaning
    /// (`--max-workers`, `--default-allowance`, `--max-allowance`); the four inactivity-watchdog
    /// thresholds have no replacement, because armador has no watchdog.
    private static let retired = [
        "TEST_MAX_WORKERS",
        "TEST_DEFAULT_ALLOWANCE",
        "TEST_MAX_ALLOWANCE",
        "TEST_INACTIVITY_TIMEOUT",
        "TEST_INACTIVITY_BUILD_TIMEOUT",
        "TEST_INACTIVITY_COLLECTOR_TIMEOUT",
        "TEST_WALL_TIMEOUT"
    ]

    /// Replay variables armador must never read from the ambient environment and forward.
    ///
    /// `TEST_RUNNER_REPLAY_RECORD_MODE` is not on the list: it is the framework's own switch, which
    /// `--record-replays` sets (``ReplayRecordMode``). What is barred is reading an ambient value, so a
    /// stray `REPLAY_RECORD_MODE=rewrite` in a shell cannot reach a run. Nothing reads
    /// `REPLAY_PLAYBACK_MODE`, in either spelling.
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
    /// It expects at least one file, so a `#filePath` climb that stops matching — this file moved, or
    /// `Sources` renamed — fails instead of every caller's loop iterating nothing and passing.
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
        // Given: every Swift file under `Projects/tools/Armador/Sources`. A quoted name is the only
        // shape in which one of these can be live code — an environment key, a `setenv`, or a help
        // string — so a comment naming a variable is allowed.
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
        // Given: the same sources.
        let sources = try Self.swiftFiles(under: Self.sourcesDirectory)

        // When/Then: none of the three names is a literal, so Replay's record mode comes from
        // `--record-replays` alone and a stray `REPLAY_RECORD_MODE=rewrite` cannot overwrite outage
        // fixtures that only a real maintenance window can recreate.
        for file in sources {
            let text = try String(contentsOf: file, encoding: .utf8)
            for name in Self.retiredForwarding {
                #expect(!text.contains("\"\(name)\""),
                        "\(file.lastPathComponent) still carries \(name) as a string literal")
            }
        }
    }
}
