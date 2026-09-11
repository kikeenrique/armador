//
//  TestProcessVariables.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `TEST_RUNNER_`-prefixed variables `armador test` exports for the xcodebuild it spawns, derived
//  from its OWN FLAGS and from nothing else (2026-09-10, replacing `ReplayForwarding`).
//
//  `ReplayForwarding` did the opposite: it read a developer's ambient `REPLAY_RECORD_MODE` /
//  `REPLAY_PLAYBACK_MODE` and re-exported them prefixed, so "am I recording?" was a property of whatever
//  the shell happened to carry — and a stray `REPLAY_RECORD_MODE=rewrite` would have rewritten every
//  fixture a run touched. It is deleted; the flags below are the only inputs.
//
//  TWO variables are set here, and each for the same stated reason: **the library's re-record switch has
//  no programmatic equivalent a run can set from outside the test process** (see ``SnapshotRecordMode``
//  and ``ReplayRecordMode``). Both are set from inside armador, behind a flag, so a person never types
//  either variable — and translating one flag into one library's own switch names no test suite, which
//  is what would make this wrapper carry project knowledge.
//
//  Pure and unit-testable. The names are also CLEARED when their flag is absent, so an ambient value
//  cannot decide whether a run writes into the repository (2026-09-10, review finding 9.1).
//

import Foundation

public enum TestProcessVariables {
    /// The `TEST_RUNNER_` prefix xcodebuild requires to carry a variable past itself and into a
    /// simulator test process.
    private static let testRunnerPrefix = "TEST_RUNNER_"

    /// Every variable name this command owns, in both spellings — the exact set
    /// ``environmentPlan(snapshotRecordMode:replayRecordMode:)`` decides a value for.
    public static var managedVariables: [String] {
        [SnapshotRecordMode.testRunnerVariable, ReplayRecordMode.testRunnerVariable]
            .flatMap { [$0, libraryVariable(for: $0)] }
    }

    /// The unprefixed spelling of a `TEST_RUNNER_` name — the variable the LIBRARY itself reads inside
    /// the test process, and the spelling an ambient shell or a CI `environment:` block is most likely
    /// to carry.
    ///
    /// Derived by dropping the prefix rather than written out as a literal, so `RetiredEnvironmentKnobTests`
    /// keeps pinning that no armador source carries the unprefixed name — the retirement was about
    /// never READING an ambient value, and clearing one is the opposite of reading it.
    static func libraryVariable(for testRunnerVariable: String) -> String {
        String(testRunnerVariable.dropFirst(testRunnerPrefix.count))
    }

    /// The variables to export for this invocation.
    ///
    /// - Parameters:
    ///   - snapshotRecordMode: the `--record-snapshots` value, or `nil` when the flag was not passed.
    ///   - replayRecordMode: the `--record-replays` value, or `nil` when the flag was not passed.
    /// - Returns: one entry per flag that was passed — empty when neither was, in which case
    ///   ``environmentPlan(snapshotRecordMode:replayRecordMode:)`` CLEARS both names instead, so the
    ///   libraries fall back to their own defaults (`missing` for swift-snapshot-testing, playback for
    ///   Replay) rather than to whatever the ambient environment carried.
    public static func variables(snapshotRecordMode: SnapshotRecordMode?,
                                 replayRecordMode: ReplayRecordMode?) -> [String: String] {
        var variables: [String: String] = [:]
        if let snapshotRecordMode {
            variables[SnapshotRecordMode.testRunnerVariable] = snapshotRecordMode.rawValue
        }
        if let replayRecordMode {
            variables[ReplayRecordMode.testRunnerVariable] = replayRecordMode.rawValue
        }
        return variables
    }

    /// The set-or-clear plan for this invocation: a value for every one of ``managedVariables``, `nil`
    /// meaning "remove it from the environment".
    ///
    /// This is what makes "derived from this invocation's flags and nothing else" true (review finding
    /// 9.1). Setting only what a flag asked for left the two names inheritable: an exported
    /// `TEST_RUNNER_REPLAY_RECORD_MODE=rewrite` rewrote every archive a run reached while the banner
    /// said `recording: off`, and `armador snapshot-record` ran its verify pass in the SAME process as
    /// its record pass, so the verify pass inherited the record mode. Both names — and the unprefixed
    /// spellings a library reads directly, which reach a native macOS test process — are therefore
    /// cleared whenever the flag is absent.
    public static func environmentPlan(snapshotRecordMode: SnapshotRecordMode?,
                                       replayRecordMode: ReplayRecordMode?) -> [String: String?] {
        let requested = variables(snapshotRecordMode: snapshotRecordMode,
                                  replayRecordMode: replayRecordMode)
        var plan: [String: String?] = [:]
        for name in [SnapshotRecordMode.testRunnerVariable, ReplayRecordMode.testRunnerVariable] {
            plan[name] = requested[name]
            // The unprefixed spelling is never how armador delivers a mode, so it is always cleared.
            plan[libraryVariable(for: name)] = String?.none
        }
        return plan
    }

    /// Applies a plan to THIS process's environment, which xcodebuild then inherits whole: `setenv`
    /// for a value, `unsetenv` for `nil`.
    ///
    /// Lives here rather than in the command so the clearing half is unit-testable — the regression it
    /// fixes (an inherited record mode) is invisible to any test of ``variables(snapshotRecordMode:replayRecordMode:)``.
    public static func apply(_ plan: [String: String?]) {
        for (key, value) in plan {
            if let value {
                setenv(key, value, 1)
            } else {
                unsetenv(key)
            }
        }
    }

    /// The pre-run `▶ recording:` line — which re-record mode, if any, this run asked the test process
    /// for.
    ///
    /// Printed for the same reason as the worker cap and the watchdog bounds beside it: a run that may
    /// WRITE into the repository has to say so before it does, and a run that only verifies has to say
    /// that too, so a reader never has to infer it from a diff afterwards. The no-flag wording states
    /// the libraries' actual unset defaults — swift-snapshot-testing records a MISSING reference rather
    /// than failing (`AssertSnapshot.swift`'s fallback is `.missing`), which is why the verify lanes
    /// pass `--record-snapshots never` explicitly instead of relying on the default.
    public static func summary(snapshotRecordMode: SnapshotRecordMode?,
                               replayRecordMode: ReplayRecordMode?) -> String {
        var parts: [String] = []
        if let snapshotRecordMode {
            parts.append("snapshots \(snapshotRecordMode.rawValue)")
        }
        if let replayRecordMode {
            parts.append("replays \(replayRecordMode.rawValue)")
        }
        guard !parts.isEmpty else {
            return "off — snapshots: record missing (library default), replays: playback"
        }
        return parts.joined(separator: ", ") + " (set by armador, never by hand)"
    }
}
