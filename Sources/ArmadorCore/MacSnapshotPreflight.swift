//
//  MacSnapshotPreflight.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// What to say of this Mac's main display before a macOS snapshot run starts.
///
/// macOS references hold 2x pixels, and a picture drawn on a display of scale 1 may be blurred against
/// them (`reference/gotchas.md` § *macOS snapshots fail in bulk on a Mac whose main display has a scale of*
/// *1*). Unlike ``MacUITestPreflight`` it never stops the run: an app may draw its pictures at 2x whatever
/// the display, so the scale alone does not say that they will differ
/// (specs/build-and-commands.md § Tests, *The macOS Snapshot preflight*).
public enum MacSnapshotPreflight {
    /// What a main display of scale 1 is.
    private static let singleScaleFinding = "the main display's scale is 1, one pixel per point"
    /// What such a display may do to the pictures, with what to do about it.
    private static let singleScaleEffect = "pictures may come out blurred against references in 2x pixels "
        + "(connect a Retina display, or select a 2x resolution, and make it the main display)"

    /// Whether `armador test` runs the preflight: a macOS run that runs tests (with or without
    /// building) and is a snapshot run — the `Snapshot` plan, or a selector naming a
    /// `<Module>SnapshotTests` target. Recording counts too: it may write a blurred picture as the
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

    /// The verdict on the main display's scale: ready with a warning at 1 and when it could not be read,
    /// ready otherwise. It is never blocked.
    public static func verdict(for conditions: MacUITestConditions) -> MacUITestPreflightVerdict {
        guard let scale = conditions.mainDisplayScale else {
            return .readyWithWarning("preflight: the main display's scale is unknown — the run goes on, "
                + "and pictures blurred against their references mean the scale was 1")
        }
        guard scale > 1 else {
            return .readyWithWarning("preflight: \(singleScaleFinding) — the run goes on, and \(singleScaleEffect); "
                + "do not keep a reference recorded here unless it was checked")
        }
        let figure = scale.formatted(.number.locale(Locale(identifier: "en_US")))
        return .ready("preflight: ok — the main display's scale is \(figure)")
    }

    /// What `armador test-preflight` adds to its answer on UI runs, or nil when a snapshot run would
    /// start without a warning.
    public static func standaloneNotice(for conditions: MacUITestConditions) -> String? {
        guard let scale = conditions.mainDisplayScale else {
            return "preflight: the main display's scale is unknown, so a macOS Snapshot run would go on with a warning"
        }
        guard scale > 1 else {
            return "preflight: \(singleScaleFinding), so a macOS Snapshot run would go on with a warning, "
                + "and \(singleScaleEffect)"
        }
        return nil
    }
}
