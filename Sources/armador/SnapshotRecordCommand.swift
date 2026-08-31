//
//  SnapshotRecordCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador snapshot-record <Module> [--visionos|--macos]` — safely record MISSING snapshot references,
//  then verify (ADR-0022, from the snapshot-record shell task). Records `record=missing` so it NEVER
//  overwrites an existing reference (it can't silently launder a regression the way `record=all` can),
//  reports exactly which PNGs changed (the ground-truth signal — a green exit is NOT proof a ref was
//  written), then re-verifies with a normal no-record run. To intentionally update an existing
//  reference, delete that one PNG first, then run this.
//
//  Both passes drive the shared HOST-LESS `ExampleApp-Snapshot` scheme scoped with
//  `-only-testing:<Target>`, NOT the per-module scheme (ADR-0019 T3.6) — the only path that records
//  off-iOS: the per-module scheme links the sim x86_64 SnapshotTesting slice on visionOS and bundles an
//  iOS-TEST_HOST unit target on macOS, both fatal. `--visionos` / `--macos` pick the slice; all three
//  platforms' refs share the module's one `__Snapshots__/` folder (slug-suffixed names).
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

    @Flag(name: .customLong("visionos"), help: "Record/verify the module's visionOS slice (ADR-0019).")
    var visionOSSlice = false

    @Flag(name: .customLong("macos"), help: "Record/verify the module's macOS slice (ADR-0019).")
    var macOSSlice = false

    /// The record/verify platform: iOS unless a slice flag picked another (ADR-0019).
    private var platform: Platform {
        visionOSSlice ? .visionOS : (macOSSlice ? .macOS : .iOS)
    }

    /// Per-platform label suffix so slices don't clobber each other's result bundles/logs.
    private var labelSuffix: String {
        switch platform {
        case .iOS:
            ""
        case .macOS:
            "-macOS"
        case .visionOS:
            "-visionOS"
        }
    }

    func validate() throws {
        if visionOSSlice, macOSSlice {
            throw ValidationError("pass at most one of --visionos / --macos.")
        }
    }

    func run() throws {
        let plan = SnapshotRecordPlan(module: module)
        let layout = ReleaseLayout.fromEnvironment()
        let testsDir = layout.root.appendingPathComponent(plan.testsDirectory)
        guard FileManager.default.fileExists(atPath: testsDir.path) else {
            throw ValidationError("no SnapshotTests directory for module '\(module)' (looked in \(plan.testsDirectory)).")
        }

        // Record pass: snapshot-testing reports a newly-recorded test as a failure (that's how it
        // signals a write), so a non-zero exit here is expected — the git diff below is the real signal.
        // Scheme is the shared ExampleApp-Snapshot scoped by -only-testing (T3.6), never the
        // per-module scheme (which breaks off-iOS). Most of its targets are host-less; a few carry a
        // minimal host app on the iOS arm (Module+SnapshotTests § snapshotHostAppName) — recording is
        // unaffected either way, `TEST_RUNNER_`-prefixed env reaches a hosted process too.
        print(
            "▶︎ Recording missing references for \(plan.target) on \(platform.rawValue) (record=missing — existing refs untouched)…"
        )
        setenv("TEST_RUNNER_SNAPSHOT_TESTING_RECORD", "missing", 1)
        try? TestCommand.parse([
            platform.rawValue,
            "ExampleApp-Snapshot",
            "--label",
            "Record\(labelSuffix)",
            plan.onlyTestingArgument
        ])
        .run()
        unsetenv("TEST_RUNNER_SNAPSHOT_TESTING_RECORD")

        print("\n▶︎ References changed by the record pass:")
        let changed = try Shell.run("git", ["status", "--porcelain", "--", plan.snapshotsDirectory], echo: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        print(changed.isEmpty ? "   (none — every reference already existed, or the run matched no tests)" : changed)

        print("\n▶︎ Verifying (no record) — new references must reproduce deterministically…")
        try TestCommand.parse([
            platform.rawValue,
            "ExampleApp-Snapshot",
            "--label",
            "SnapshotVerify\(labelSuffix)",
            plan.onlyTestingArgument
        ])
        .run()

        print("\n✅ snapshot-record done. Review the changed PNGs above (Read them) before committing.")
    }
}
