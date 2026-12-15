//
//  TestProcessVariables.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The `TEST_RUNNER_`-prefixed variables `armador test` exports for the xcodebuild it spawns, derived
/// from its own flags and nothing else.
///
/// Neither library's re-record switch can be set from outside the test process except through an
/// environment variable (``SnapshotRecordMode``, ``ReplayRecordMode``), so armador sets them behind a
/// flag and clears them when the flag is absent: an ambient value never decides whether a run writes
/// into the repository (`specs/build-and-commands.md` § Recording flags; the decision is ADR-0006).
///
/// The iPhone Duo display a `--device duo-cover|duo-inner` run asks for travels the same way
/// (``duoDisplayVariable``): the UI tests read it and set the hinge themselves with `XCUIDevice.hinge`,
/// so armador drives no simulator from outside the test.
public enum TestProcessVariables {
    /// The `TEST_RUNNER_` prefix xcodebuild requires to carry a variable past itself and into a
    /// simulator test process.
    private static let testRunnerPrefix = "TEST_RUNNER_"

    /// The variable naming the iPhone Duo display the UI tests make active, `cover` or `inner`
    /// (``TestDevice/duoDisplay``); the test process reads it without the prefix, as
    /// `ARMADOR_DUO_DISPLAY`.
    public static let duoDisplayVariable = "TEST_RUNNER_ARMADOR_DUO_DISPLAY"

    /// The variable naming the absolute folder holding a `--fixture-copies` run's fresh copies
    /// (``FixtureCopiesPlan``); the test process reads it without the prefix, as
    /// `ARMADOR_FIXTURE_COPIES`. A sandboxed macOS UI-test runner cannot always copy the fixtures itself,
    /// so armador makes the copies and only their place travels.
    public static let fixtureCopiesVariable = "TEST_RUNNER_ARMADOR_FIXTURE_COPIES"

    /// The `TEST_RUNNER_` names this command sets or clears on every run.
    private static var testRunnerVariables: [String] {
        [
            SnapshotRecordMode.testRunnerVariable,
            ReplayRecordMode.testRunnerVariable,
            duoDisplayVariable,
            fixtureCopiesVariable
        ]
    }

    /// Every variable name this command owns, in both spellings — the exact set
    /// ``environmentPlan(snapshotRecordMode:replayRecordMode:duoDisplay:fixtureCopies:)`` decides a
    /// value for.
    public static var managedVariables: [String] {
        testRunnerVariables.flatMap { [$0, libraryVariable(for: $0)] }
    }

    /// The unprefixed spelling of a `TEST_RUNNER_` name — the variable the LIBRARY itself reads inside
    /// the test process, and the spelling an ambient shell or a CI `environment:` block is most likely
    /// to carry.
    ///
    /// Derived rather than written as a literal, so `RetiredEnvironmentKnobTests` can keep asserting
    /// that no armador source names the unprefixed variable: armador clears it, never reads it.
    static func libraryVariable(for testRunnerVariable: String) -> String {
        String(testRunnerVariable.dropFirst(testRunnerPrefix.count))
    }

    /// The variables to export for this invocation.
    ///
    /// - Parameters:
    ///   - snapshotRecordMode: the `--record-snapshots` value, or `nil` when the flag was not passed.
    ///   - replayRecordMode: the `--record-replays` value, or `nil` when the flag was not passed.
    ///   - duoDisplay: the Duo display `--device` asks for (``TestDevice/duoDisplay``), or `nil` for any
    ///     other device and without `--device`.
    ///   - fixtureCopies: the absolute path of the folder `--fixture-copies` filled
    ///     (``FixtureCopiesPlan/destination``), or `nil` when the flag was not passed.
    /// - Returns: one entry per flag that was passed — empty when none was, in which case
    ///   ``environmentPlan(snapshotRecordMode:replayRecordMode:duoDisplay:fixtureCopies:)`` CLEARS the
    ///   names instead, so the libraries fall back to their own defaults (`missing` for
    ///   swift-snapshot-testing, playback for Replay), the UI tests leave the hinge alone and find no
    ///   copies, rather than following whatever the ambient environment carried.
    public static func variables(snapshotRecordMode: SnapshotRecordMode?,
                                 replayRecordMode: ReplayRecordMode?,
                                 duoDisplay: String? = nil,
                                 fixtureCopies: String? = nil) -> [String: String] {
        var variables: [String: String] = [:]
        if let snapshotRecordMode {
            variables[SnapshotRecordMode.testRunnerVariable] = snapshotRecordMode.rawValue
        }
        if let replayRecordMode {
            variables[ReplayRecordMode.testRunnerVariable] = replayRecordMode.rawValue
        }
        if let duoDisplay {
            variables[duoDisplayVariable] = duoDisplay
        }
        if let fixtureCopies {
            variables[fixtureCopiesVariable] = fixtureCopies
        }
        return variables
    }

    /// The set-or-clear plan for this invocation: a value for every one of ``managedVariables``, `nil`
    /// meaning "remove it from the environment".
    ///
    /// Setting only what a flag asked for would leave the names inheritable — from the shell, or from
    /// `snapshot-record`'s record pass into its verify pass in the same process. So every name, and the
    /// unprefixed spellings a native macOS test process reads directly, are cleared when the flag is
    /// absent.
    public static func environmentPlan(snapshotRecordMode: SnapshotRecordMode?,
                                       replayRecordMode: ReplayRecordMode?,
                                       duoDisplay: String? = nil,
                                       fixtureCopies: String? = nil) -> [String: String?] {
        let requested = variables(snapshotRecordMode: snapshotRecordMode,
                                  replayRecordMode: replayRecordMode,
                                  duoDisplay: duoDisplay,
                                  fixtureCopies: fixtureCopies)
        var plan: [String: String?] = [:]
        for name in testRunnerVariables {
            plan[name] = requested[name]
            // The unprefixed spelling is never how armador delivers a mode, so it is always cleared.
            plan[libraryVariable(for: name)] = String?.none
        }
        return plan
    }

    /// Applies a plan to THIS process's environment, which xcodebuild then inherits whole: `setenv`
    /// for a value, `unsetenv` for `nil`.
    ///
    /// It lives here rather than in the command so the clearing half is unit-testable; an inherited
    /// record mode is invisible to a test of ``variables(snapshotRecordMode:replayRecordMode:)``.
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
    /// A run that may write into the repository says so before it does, and one that only verifies says
    /// that too. The no-flag wording states the libraries' real defaults: swift-snapshot-testing
    /// records a missing reference rather than failing, which is why the verify lanes pass `never`.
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
