//
//  MacSnapshotPreflight.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Whether this Mac's main display can host a macOS snapshot run before one starts.
///
/// macOS references hold 2x pixels, and a picture drawn on a display of scale 1 is blurred against them
/// (`reference/gotchas.md` § *macOS snapshots fail in bulk on a Mac whose main display has a scale of 1*).
/// As in ``MacUITestPreflight``, only a value that was read stops the run
/// (specs/build-and-commands.md § Tests, *The macOS Snapshot preflight*).
public enum MacSnapshotPreflight {
    /// What a main display of scale 1 is, with what to do about it.
    private static let singleScaleFinding = "the main display's scale is 1, one pixel per point "
        + "(connect a Retina display, or select a 2x resolution, and make it the main display)"

    /// Whether `armador test` runs the preflight: a macOS run that runs tests (with or without
    /// building) and is a snapshot run — the `Snapshot` plan, or a selector naming a
    /// `<Module>SnapshotTests` target. Recording counts too: it would write the blurred picture as the
    /// reference.
    ///
    /// - Parameters:
    ///   - platform: The platform under test; a simulator has a scale of its own.
    ///   - runsTests: Whether the build mode runs tests; building only draws nothing.
    ///   - arguments: The xcodebuild arguments forwarded verbatim.
    public static func applies(platform: Platform, runsTests: Bool, arguments: [String]) -> Bool {
        guard platform == .macOS, runsTests else {
            return false
        }
        if TestInvocation.testPlan(in: arguments) == TestPlanCheck.planName(for: .snapshot) {
            return true
        }
        let snapshotSuffix = TestKind.snapshot.directory
        return MacUITestPreflight.selectedTargets(in: arguments).contains { $0.hasSuffix(snapshotSuffix) }
    }

    /// The verdict on the main display's scale: blocked at 1, ready with a warning when it could not be
    /// read, ready otherwise.
    public static func verdict(for conditions: MacUITestConditions) -> MacUITestPreflightVerdict {
        guard let scale = conditions.mainDisplayScale else {
            return .readyWithWarning("preflight: the main display's scale is unknown — the run goes on, "
                + "and pictures blurred against their references mean the scale was 1")
        }
        guard scale > 1 else {
            return .blocked("preflight: macOS snapshots cannot be compared on this Mac — \(singleScaleFinding). "
                + "Snapshots are compared at the display's scale, so pictures would not match references in 2x pixels; "
                + "nothing was built or run")
        }
        let figure = scale.formatted(.number.locale(Locale(identifier: "en_US")))
        return .ready("preflight: ok — the main display's scale is \(figure)")
    }

    /// What `armador test-preflight` adds to its answer on UI runs, or nil when a snapshot run would
    /// start without a warning. Its exit status answers for a UI run only, so the line says so.
    public static func standaloneNotice(for conditions: MacUITestConditions) -> String? {
        guard let scale = conditions.mainDisplayScale else {
            return "preflight: the main display's scale is unknown, so a macOS Snapshot run would go on with a warning"
        }
        guard scale > 1 else {
            return "preflight: a macOS Snapshot run would be refused — \(singleScaleFinding); "
                + "the exit status answers for a UI run only"
        }
        return nil
    }
}
