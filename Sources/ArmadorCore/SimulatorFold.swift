//
//  SimulatorFold.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// Sets a foldable simulator's pose with `axe hinge` and confirms it with `axe posture --json`, for
/// `armador showcase` and `armador test --device duo-cover|duo-inner` alike.
///
/// The confirmation is the point: AXe returning is not proof, so the display the pose must leave active
/// has to be the active one, or the run stops before anything is launched on the wrong display.
public enum SimulatorFold {
    /// Folds or unfolds the booted device `udid` and confirms the pose.
    ///
    /// The posture is read and logged first, so a fold that fails names the state it started from
    /// (reference/gotchas.md § *After an erase and boot, the iPhone Duo can refuse to switch displays*).
    /// `axe hinge` waits at most its own 8 s for the display; a fold that does not take stops the run and
    /// is not sent again — re-sending was observed not to help.
    ///
    /// - Parameters:
    ///   - pose: The pose to set.
    ///   - udid: The booted simulator's UDID.
    /// - Returns: The confirmed pose as one line — `closed, cover display active at 0°` — the line the
    ///   showcase README and the `armador test` banner print.
    /// - Throws: ``SimulatorFoldError/hingeFailed(subcommand:before:)`` when AXe's wait runs out,
    ///   ``SimulatorFoldError/didNotTake(subcommand:activeRole:expectedRole:)`` when another display is
    ///   active afterwards, or a decoding error when AXe prints no posture.
    @discardableResult
    public static func set(_ pose: ShowcaseHingePose, udid: String) async throws -> String {
        let read = try? await posture(udid: udid)
        let before = read?.summary ?? "unread"
        ArmadorLog.output.info("▶ posture before the fold: \(before); axe hinge \(pose.axeSubcommand)")
        do {
            try await Shell.run("axe", ["hinge", pose.axeSubcommand, "--udid", udid])
        } catch {
            throw SimulatorFoldError.hingeFailed(subcommand: pose.axeSubcommand, before: before)
        }
        let after = try await posture(udid: udid)
        guard after.matches(pose) else {
            throw SimulatorFoldError.didNotTake(subcommand: pose.axeSubcommand,
                                                activeRole: after.activeDisplay.role,
                                                expectedRole: pose.activeDisplayRole)
        }
        let line = summary(of: pose, posture: after)
        ArmadorLog.output.info("✓ pose: \(line)")
        return line
    }

    /// `axe posture --json` for `udid`, decoded.
    private static func posture(udid: String) async throws -> ShowcasePosture {
        let json = try await Shell.run("axe",
                                       ["posture", "--udid", udid, "--json"],
                                       echo: false,
                                       stream: false,
                                       mergeStandardError: false)
        return try ShowcasePosture.decode(json)
    }

    /// The one-line account of a confirmed pose: `<pose>, <role> display active[ at <angle>°]`.
    ///
    /// - Parameters:
    ///   - pose: The pose that was set.
    ///   - posture: What `axe posture --json` reported after it.
    /// - Returns: The line, with the angle only when AXe reported one.
    public static func summary(of pose: ShowcaseHingePose, posture: ShowcasePosture) -> String {
        let angle = posture.hingeAngle.map { " at \(Int($0.rounded()))°" } ?? ""
        return "\(pose.rawValue), \(posture.activeDisplay.role) display active\(angle)"
    }
}
