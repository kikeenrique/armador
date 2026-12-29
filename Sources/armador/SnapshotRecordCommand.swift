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
/// by `-only-testing:`, not the per-module scheme, because that scheme's plan holds the module's
/// snapshot target on every platform it builds for (ADR-0001).
/// specs/build-and-commands.md § Snapshots: recording and diagnosing.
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

    @Flag(name: .customLong("tvos"), help: "Record/verify the module's tvOS slice.")
    var tvOSSlice = false

    /// The xcodebuild route of both passes, so they always run through the same program.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.snapshotRecordHelp)
    var route: XcodebuildRoute = .testDefault

    /// The slice is checked after the flags agree, the default iOS slice included, and against the scheme
    /// both passes run: a platform may sit on the tests scheme only.
    func validate() throws {
        try selectedSlice().platform.requireDeclared(scheme: Self.scheme)
    }

    func run() async throws {
        let slice = try selectedSlice()
        let plan = SnapshotRecordPlan(module: module, suite: suite)
        let layout = ReleaseLayout.fromEnvironment()
        let testsDir = layout.root.appendingPathComponent(plan.testsDirectory)
        guard FileManager.default.fileExists(atPath: testsDir.path) else {
            throw ValidationError("no SnapshotTests directory for module '\(module)' (looked in \(plan.testsDirectory)).")
        }

        ArmadorLog.output.info(
            """
            ▶︎ Recording missing references for \(suite.map { "\(plan.target)/\($0)" } ?? plan.target) \
            on \(slice.platform.rawValue) (record=missing — existing refs untouched)…
            """
        )
        // Parsed apart from the run: a refused command line is an error of its own, while the run's
        // non-zero exit is expected, since swift-snapshot-testing reports a recorded reference as a
        // failure; the git status below is the real signal.
        let recordPass = try testPass(label: "Record", mode: .missing, plan: plan, slice: slice)
        do {
            try await recordPass.run()
        } catch let exit as ExitCode where exit.rawValue == MacUITestPreflight.refusedExitCode {
            // Refused for the Mac's state: nothing ran, so there is no change to report and nothing to verify.
            throw exit
        } catch {
            // Expected, as said above.
        }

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
        try await testPass(label: "SnapshotVerify", mode: .never, plan: plan, slice: slice).run()

        ArmadorLog.output.info("\n✅ snapshot-record done. Review the changed PNGs above (Read them) before committing.")
    }

    /// The slice the flags name, their conflict as a usage error.
    private func selectedSlice() throws -> SnapshotRecordSlice {
        do throws(SnapshotRecordSliceError) {
            return try SnapshotRecordSlice.selected(visionOS: visionOSSlice, macOS: macOSSlice, tvOS: tvOSSlice)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// One pass of the Snapshot plan over the module's target, parsed and validated but not run.
    ///
    /// The mode is a flag, not a `setenv`: `TestCommand` is the one place that knows the library's variable.
    private func testPass(label: String,
                          mode: SnapshotRecordMode,
                          plan: SnapshotRecordPlan,
                          slice: SnapshotRecordSlice) throws -> TestCommand {
        try TestCommand.parse([
            slice.platform.rawValue,
            Self.scheme,
            "--label",
            label + slice.labelSuffix,
            "-testPlan",
            Self.testPlan,
            "--record-snapshots",
            mode.rawValue,
            "--xcodebuild=\(route.rawValue)",
            plan.onlyTestingArgument
        ])
    }
}
