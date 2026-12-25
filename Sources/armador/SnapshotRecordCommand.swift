//
//  SnapshotRecordCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador snapshot-record` — records only MISSING references, reports which PNGs changed (a green
/// exit is no proof a reference was written), then verifies with `never`.
///
/// Recording `missing` never overwrites a reference, so a drifted one cannot be laundered; to update
/// one on purpose, delete its PNG first. Both passes run the shared test scheme's Snapshot plan scoped
/// by `-only-testing:`, not the per-module scheme, because that is the only path that records off-iOS
/// (ADR-0001). specs/build-and-commands.md § Snapshots: recording and diagnosing.
struct SnapshotRecordCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "snapshot-record",
        abstract: "Record only MISSING snapshot refs for a module, report what changed, then verify."
    )

    /// The one test scheme and its plan holding the `<Module>SnapshotTests` targets, defined once so the
    /// record and verify passes cannot select differently.
    private static let scheme = AppIdentity.testsScheme
    private static let testPlan = "Snapshot"

    @Argument(help: "Module whose <Module>SnapshotTests target to record (e.g. FeatureSearch).")
    var module: String

    @Option(name: .customLong("suite"),
            help: "Narrow to one suite or case inside the target (e.g. MacPanelSnapshotTests[/places]).")
    var suite: String?

    @Flag(name: .customLong("visionos"), help: "Record/verify the module's visionOS slice (ADR-0001).")
    var visionOSSlice = false

    @Flag(name: .customLong("macos"), help: "Record/verify the module's macOS slice (ADR-0001).")
    var macOSSlice = false

    /// The xcodebuild route of both passes, so they always run through the same program.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.snapshotRecordHelp)
    var route: XcodebuildRoute = .testDefault

    /// The record/verify platform: iOS unless a slice flag picked another (ADR-0001).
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
        case .watchOS:
            // No slice flag selects watchOS: its snapshots are not part of the test matrix.
            "-watchOS"
        case .tvOS:
            // No slice flag selects tvOS: armador records no tvOS snapshots.
            "-tvOS"
        }
    }

    /// The slice is checked after the flags agree, the default iOS slice included: the shared test scheme
    /// of an app without that platform has no such slice to record.
    func validate() throws {
        if visionOSSlice, macOSSlice {
            throw ValidationError("pass at most one of --visionos / --macos.")
        }
        try platform.requireDeclared()
    }

    func run() async throws {
        let plan = SnapshotRecordPlan(module: module, suite: suite)
        let layout = ReleaseLayout.fromEnvironment()
        let testsDir = layout.root.appendingPathComponent(plan.testsDirectory)
        guard FileManager.default.fileExists(atPath: testsDir.path) else {
            throw ValidationError("no SnapshotTests directory for module '\(module)' (looked in \(plan.testsDirectory)).")
        }

        // swift-snapshot-testing reports a recorded reference as a failure, so a non-zero exit here is
        // expected; the git status below is the real signal.
        ArmadorLog.output.info(
            """
            ▶︎ Recording missing references for \(suite.map { "\(plan.target)/\($0)" } ?? plan.target) \
            on \(platform.rawValue) (record=missing — existing refs untouched)…
            """
        )
        // A flag, not a `setenv`: `TestCommand` is the one place that knows the library's variable.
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

        // `never` explicitly: unset, swift-snapshot-testing falls back to `missing` and would write a
        // reference for anything the record pass did not reach.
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
