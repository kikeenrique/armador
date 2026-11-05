//
//  SimulatorFold.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// Sets a foldable simulator's pose with `axe hinge` and confirms it with `axe posture --json`, for
/// `armador showcase` and `armador test --hinge` alike.
///
/// The confirmation is the point: AXe returning is not proof, so the display the pose must leave active
/// has to be the active one, or the run stops before anything is launched on the wrong display.
public enum SimulatorFold {
    /// Folds or unfolds the booted device `udid` and confirms the pose.
    ///
    /// - Parameters:
    ///   - pose: The pose to set.
    ///   - udid: The booted simulator's UDID.
    /// - Returns: The confirmed pose as one line — `closed, cover display active at 0°` — the line the
    ///   showcase README and the `armador test` banner print.
    /// - Throws: ``SimulatorFoldError/didNotTake(subcommand:activeRole:expectedRole:)`` when another
    ///   display is active afterwards; a `Shell` or decoding error when AXe fails or prints no posture.
    @discardableResult
    public static func set(_ pose: ShowcaseHingePose, udid: String) async throws -> String {
        try await Shell.run("axe", ["hinge", pose.axeSubcommand, "--udid", udid])
        let json = try await Shell.run("axe",
                                       ["posture", "--udid", udid, "--json"],
                                       echo: false,
                                       stream: false,
                                       mergeStandardError: false)
        let posture = try ShowcasePosture.decode(json)
        guard posture.matches(pose) else {
            throw SimulatorFoldError.didNotTake(subcommand: pose.axeSubcommand,
                                                activeRole: posture.activeDisplay.role,
                                                expectedRole: pose.activeDisplayRole)
        }
        let line = summary(of: pose, posture: posture)
        ArmadorLog.output.info("✓ pose: \(line)")
        return line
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
