//
//  SnapshotRecordMode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  swift-snapshot-testing's re-record switch, as an `armador test --record-snapshots <mode>` value.
//
//  This is the ONE third-party switch on the test path that genuinely has no programmatic equivalent
//  armador can use. The library exposes `record:` on `assertSnapshot`, `withSnapshotTesting(record:)`
//  and the `.snapshots(record:)` trait — all of them INSIDE the test process, in code a run cannot
//  change from outside. A "re-record everything this run touches" switch from the command line is
//  therefore only reachable through the library's environment variable, and xcodebuild strips an
//  unprefixed variable before it reaches a simulator test process, so it must travel as
//  `TEST_RUNNER_SNAPSHOT_TESTING_RECORD`.
//
//  So armador keeps the variable and hides it: the flag is what a person types, `armador test` exports
//  the prefixed variable for the xcodebuild it spawns, and no task or document tells anyone to set it by
//  hand (2026-09-10 — before that, `mise/tasks/test-record` exported it and three docs instructed a
//  reader to type it).
//
//  The variable is also CLEARED when the flag is absent, and the unprefixed spelling with it, so an
//  ambient value in a shell or a CI `environment:` block cannot decide whether a run writes into the
//  repository (2026-09-10, review finding 9.1 — `TestProcessVariables.environmentPlan`).
//

/// How `swift-snapshot-testing` treats a reference during this run.
///
/// All four of the library's `SnapshotTestingConfiguration.Record` values, listed strictest first —
/// which is the order `--help` prints them in. `never` is the one a verify lane wants: the library's
/// own fallback when the variable is unset is `missing`, so an unset variable WRITES a reference for
/// any assertion that has none, and only `never` turns a missing reference into a failure.
public enum SnapshotRecordMode: String, Sendable, CaseIterable {
    /// Write nothing; a missing reference FAILS the test. **The verify mode** — what a gate wants, and
    /// what every verify lane passes explicitly, because the library's unset default is `missing` and
    /// would write instead (`SnapshotTestingConfiguration.Record.never`).
    case never
    /// Write a reference only where none exists; verify the rest. **The library's own default when the
    /// variable is unset** — an existing reference that drifted fails loudly instead of being silently
    /// overwritten, but a brand-new assertion records rather than failing.
    case missing
    /// Re-record only the references whose comparison failed.
    case failed
    /// Overwrite every reference the run reaches. Golden-file `--force`: read the changed-refs report
    /// and the images afterwards (gotchas § *Record MISSING snapshot refs*).
    case all

    /// The variable name the library reads inside the test process, with the `TEST_RUNNER_` prefix
    /// xcodebuild requires to forward it there at all.
    public static let testRunnerVariable = "TEST_RUNNER_SNAPSHOT_TESTING_RECORD"
}
