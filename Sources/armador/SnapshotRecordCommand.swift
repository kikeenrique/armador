//
//  SnapshotRecordCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador snapshot-record <Module>` — safely record MISSING snapshot references, then verify
//  (ADR-0022, from the snapshot-record shell task). Records `record=missing` so it NEVER overwrites an
//  existing reference (it can't silently launder a regression the way `record=all` can), reports
//  exactly which PNGs changed (the ground-truth signal — a green exit is NOT proof a ref was written),
//  then re-verifies with a normal no-record run. To intentionally update an existing reference, delete
//  that one PNG first, then run this.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct SnapshotRecordCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "snapshot-record",
        abstract: "Record only MISSING snapshot refs for a module, report what changed, then verify."
    )

    @Argument(help: "Module whose <Module>SnapshotTests target to record (e.g. FeatureSearch).")
    var module: String

    func run() throws {
        let plan = SnapshotRecordPlan(module: module)
        let layout = ReleaseLayout.fromEnvironment()
        let testsDir = layout.root.appendingPathComponent(plan.testsDirectory)
        guard FileManager.default.fileExists(atPath: testsDir.path) else {
            throw ValidationError("no SnapshotTests directory for module '\(module)' (looked in \(plan.testsDirectory)).")
        }

        // Record pass: snapshot-testing reports a newly-recorded test as a failure (that's how it
        // signals a write), so a non-zero exit here is expected — the git diff below is the real signal.
        print("▶︎ Recording missing references for \(plan.target) (record=missing — existing refs untouched)…")
        setenv("TEST_RUNNER_SNAPSHOT_TESTING_RECORD", "missing", 1)
        try? TestCommand.parse(["ios", module, "--label", "Record", plan.onlyTestingArgument]).run()
        unsetenv("TEST_RUNNER_SNAPSHOT_TESTING_RECORD")

        print("\n▶︎ References changed by the record pass:")
        let changed = try Shell.run("git", ["status", "--porcelain", "--", plan.snapshotsDirectory], echo: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        print(changed.isEmpty ? "   (none — every reference already existed, or the run matched no tests)" : changed)

        print("\n▶︎ Verifying (no record) — new references must reproduce deterministically…")
        try TestCommand.parse(["ios", module, "--label", "SnapshotVerify", plan.onlyTestingArgument]).run()

        print("\n✅ snapshot-record done. Review the changed PNGs above (Read them) before committing.")
    }
}
