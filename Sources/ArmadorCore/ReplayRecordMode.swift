//
//  ReplayRecordMode.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How `Replay` treats a HAR archive during this run — the three values Replay accepts, verbatim, as
/// an `armador test --record-replays <mode>` value.
///
/// Replay's trait takes no `record:` and reads `REPLAY_RECORD_MODE` on every test, so the flag reaches
/// it only through that variable, set by armador with the `TEST_RUNNER_` prefix xcodebuild needs to
/// forward it. Which archive records is decided by the tests the run reaches, so the flag carries no
/// project knowledge. `specs/build-and-commands.md` § Recording flags.
public enum ReplayRecordMode: String, Sendable, CaseIterable {
    /// Never record: play back, and fail a test whose archive is missing. Replay's own default, and
    /// what a run that does not pass the flag gets.
    case none
    /// Record only where an archive is missing; play back the rest. **The safe mode** — an existing
    /// fixture is left byte-for-byte alone.
    case once
    /// Rewrite every archive the run reaches, from scratch. Golden-file `--force`: scope it with
    /// `-only-testing:` or it overwrites every fixture the run touches.
    case rewrite

    /// The variable name Replay reads inside the test process, with the `TEST_RUNNER_` prefix
    /// xcodebuild requires to forward it there at all.
    public static let testRunnerVariable = "TEST_RUNNER_REPLAY_RECORD_MODE"
}
