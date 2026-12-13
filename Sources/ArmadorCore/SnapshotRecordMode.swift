//
//  SnapshotRecordMode.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How `swift-snapshot-testing` treats a reference during this run — the `armador test
/// --record-snapshots <mode>` value.
///
/// The library's `record:` switches all live inside the test process, so a command-line switch reaches
/// it only through its environment variable, which armador sets from the flag and clears without it
/// (`specs/build-and-commands.md` § Recording flags). All four `SnapshotTestingConfiguration.Record`
/// values, strictest first, as `--help` prints them. Only `never` makes a missing reference a failure:
/// the library's unset default is `missing`, which writes one.
public enum SnapshotRecordMode: String, Sendable, CaseIterable {
    /// Write nothing; a missing reference fails the test. The verify mode every verify lane passes
    /// explicitly (`SnapshotTestingConfiguration.Record.never`).
    case never
    /// Write a reference only where none exists; verify the rest. The library's default when the
    /// variable is unset: a drifted reference fails, but a new assertion records rather than failing.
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
