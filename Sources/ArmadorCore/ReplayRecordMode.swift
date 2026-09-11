//
//  ReplayRecordMode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Replay's record mode, as an `armador test --record-replays <mode>` value.
//
//  The second third-party switch on the test path with no programmatic equivalent a run can set from
//  outside the test process — the same shape as ``SnapshotRecordMode``, for the same reason. Replay
//  0.6.0's `ReplayTrait.init` takes name, matchers, filters, directory, rootURL, stubs and scope and
//  **no `record:`**; `provideScope` calls `Replay.RecordMode.fromEnvironment()`, i.e. reads
//  `REPLAY_RECORD_MODE`, on every test. There is no session hook that sets it either. So a
//  "record what this run finds missing" switch from the command line is only reachable through the
//  library's environment variable, and xcodebuild strips an unprefixed variable before it reaches a
//  simulator test process — hence the `TEST_RUNNER_` name below.
//
//  Armador keeps the variable and hides it: the flag is what a person types, `armador test` exports the
//  prefixed variable for the xcodebuild it spawns, and no task or document tells anyone to set it by
//  hand. Not passing the flag exports nothing, and Replay's own default (`none`) is then playback.
//
//  Translating one flag into one library's own switch names no test suite, so it does not make this
//  wrapper carry project knowledge (`WrapperHasNoProjectKnowledgeTests`). WHICH archive gets recorded
//  is decided entirely by which tests the run reaches — a plain `-only-testing:` a caller types.
//

/// How `Replay` treats a HAR archive during this run — the three values Replay 0.6.0 accepts, verbatim.
public enum ReplayRecordMode: String, Sendable, CaseIterable {
    /// Never record: play back, and fail a test whose archive is missing. Replay's own default, and what
    /// every run that does not pass the flag gets — because nothing is exported at all.
    case none
    /// Record only where an archive is missing; play back the rest. **The safe mode** — an existing
    /// fixture is left byte-for-byte alone, so a re-record can never destroy dated evidence.
    case once
    /// Rewrite every archive the run reaches, from scratch. Golden-file `--force`: scope it with
    /// `-only-testing:` or it overwrites every fixture the run touches.
    case rewrite

    /// The variable name Replay reads inside the test process, with the `TEST_RUNNER_` prefix
    /// xcodebuild requires to forward it there at all.
    public static let testRunnerVariable = "TEST_RUNNER_REPLAY_RECORD_MODE"
}
