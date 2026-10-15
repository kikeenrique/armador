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
//  `--suite <Suite>[/<case>]` narrows both passes further, inside the module's target. This is the
//  path to reach for instead of recording through a SCHEME whose test action drags other kinds of
//  test along: the app scheme `ExampleApp` tests every Application target, XCUITests included, so
//  `test-record ExampleApp` pays the whole UI suite (and the TC-34 3D-orbit flake — 655 s in T4) to
//  write a couple of PNGs. `test-record` now refuses that scheme and points here.
//
//  Both passes drive the shared test scheme narrowed to its HOST-LESS snapshot test plan and scoped
//  with `-only-testing:<Target>`, NOT the per-module scheme (ADR-0019 T3.6) — the only path that records
//  off-iOS: the per-module scheme links the sim x86_64 SnapshotTesting slice on visionOS and bundles an
//  iOS-TEST_HOST unit target on macOS, both fatal. `--visionos` / `--macos` pick the slice; all three
//  platforms' refs share the module's one `__Snapshots__/` folder (slug-suffixed names).
//
//  `--xcodebuild direct|via-tuist` is forwarded to both `armador test` passes (`--xcodebuild=<value>`),
//  so the record and verify passes always run through the same program; the default is `armador test`'s.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SnapshotRecordCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "snapshot-record",
        abstract: "Record only MISSING snapshot refs for a module, report what changed, then verify."
    )

    /// The one test scheme, and the plan inside it that holds the `<Module>SnapshotTests` targets.
    /// Named here rather than inline because both passes below use the identical pair, and a single
    /// definition is what keeps the record pass and the verify pass from ever selecting differently.
    private static let scheme = "ExampleApp-Tests"
    private static let testPlan = "Snapshot"

    @Argument(help: "Module whose <Module>SnapshotTests target to record (e.g. FeatureSearch).")
    var module: String

    @Option(name: .customLong("suite"),
            help: "Narrow to one suite or case inside the target (e.g. MacPanelSnapshotTests[/places]).")
    var suite: String?

    @Flag(name: .customLong("visionos"), help: "Record/verify the module's visionOS slice (ADR-0019).")
    var visionOSSlice = false

    @Flag(name: .customLong("macos"), help: "Record/verify the module's macOS slice (ADR-0019).")
    var macOSSlice = false

    /// The xcodebuild route of BOTH passes, forwarded to each `armador test` run as `--xcodebuild=<value>`
    /// — so the record pass and the verify pass always run through the same program.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.snapshotRecordHelp)
    var route: XcodebuildRoute = .testDefault

    // The record pass and the verify pass below cannot be rendered by two different Xcodes, and
    // nothing here has to arrange that: both run in THIS process, under the one `DEVELOPER_DIR` the
    // branch's pin put in the environment.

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

    func run() async throws {
        let plan = SnapshotRecordPlan(module: module, suite: suite)
        let layout = ReleaseLayout.fromEnvironment()
        let testsDir = layout.root.appendingPathComponent(plan.testsDirectory)
        guard FileManager.default.fileExists(atPath: testsDir.path) else {
            throw ValidationError("no SnapshotTests directory for module '\(module)' (looked in \(plan.testsDirectory)).")
        }

        // Record pass: snapshot-testing reports a newly-recorded test as a failure (that's how it
        // signals a write), so a non-zero exit here is expected — the git diff below is the real signal.
        // Scheme is the shared test scheme, narrowed to the snapshot PLAN and scoped by -only-testing
        // (T3.6), never the per-module scheme (which breaks off-iOS). Most of the plan's targets are
        // host-less; a few carry a
        // minimal host app on the iOS arm (Module+SnapshotTests § snapshotHostAppName) — recording is
        // unaffected either way, `TEST_RUNNER_`-prefixed env reaches a hosted process too.
        ArmadorLog.output.info(
            """
            ▶︎ Recording missing references for \(suite.map { "\(plan.target)/\($0)" } ?? plan.target) \
            on \(platform.rawValue) (record=missing — existing refs untouched)…
            """
        )
        // The record mode travels as `armador test --record-snapshots missing`, not as a `setenv` around
        // the call: `TestCommand` owns the translation into swift-snapshot-testing's own
        // `TEST_RUNNER_`-prefixed variable (see `TestProcessVariables`), so there is exactly one place
        // that knows the library's variable name and exactly one place that scopes it to a run.
        try? await TestCommand.parse([
            platform.rawValue,
            Self.scheme,
            "--label",
            "Record\(labelSuffix)",
            "-testPlan",
            Self.testPlan,
            "--record-snapshots",
            SnapshotRecordMode.missing.rawValue,
            "--xcodebuild=\(route.rawValue)",
            plan.onlyTestingArgument
        ])
        .run()

        ArmadorLog.output.info("\n▶︎ References changed by the record pass:")
        let changed = try await Shell.run("git",
                                          ["status", "--porcelain", "--", plan.snapshotsDirectory],
                                          echo: false,
                                          stream: false)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        ArmadorLog.output.info(
            "\(changed.isEmpty ? "   (none — every reference already existed, or the run matched no tests)" : changed)"
        )

        // `--record-snapshots never` is passed EXPLICITLY, not left to the library's default: unset,
        // swift-snapshot-testing falls back to `missing` and would write a reference for anything the
        // record pass above did not reach, which is not a verification. `TestCommand` also clears both
        // record variables when the flag is absent, so this pass could not inherit the record pass's
        // mode either way — the explicit `never` is what makes the pass strict rather than merely clean.
        ArmadorLog.output.info("\n▶︎ Verifying (record=never) — new references must reproduce deterministically…")
        try await TestCommand.parse([
            platform.rawValue,
            Self.scheme,
            "--label",
            "SnapshotVerify\(labelSuffix)",
            "-testPlan",
            Self.testPlan,
            "--record-snapshots",
            SnapshotRecordMode.never.rawValue,
            "--xcodebuild=\(route.rawValue)",
            plan.onlyTestingArgument
        ])
        .run()

        ArmadorLog.output.info("\n✅ snapshot-record done. Review the changed PNGs above (Read them) before committing.")
    }
}
