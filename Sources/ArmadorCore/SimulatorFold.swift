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
    /// When an inactive display is still lit, as after an erase and boot, the other pose is set first
    /// (``hingeSequence(for:before:)``). `axe hinge` waits at most its own 8 s for the display; a fold that
    /// does not take stops the run and is not sent again — re-sending was observed not to help.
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
        let sequence = hingeSequence(for: pose, before: read)
        let verbs = sequence.map { "axe hinge \($0.axeSubcommand)" }.joined(separator: ", then ")
        ArmadorLog.output.info("▶ posture before the fold: \(before); \(verbs)")
        for step in sequence {
            do {
                try await Shell.run("axe", ["hinge", step.axeSubcommand, "--udid", udid])
            } catch {
                // AXe gives up when the other display stays lit ("the active display is unknown") even
                // though the posture already reads the asked-for display active; that is the fold taken.
                guard let now = try? await posture(udid: udid), now.matches(step) else {
                    throw SimulatorFoldError.hingeFailed(subcommand: step.axeSubcommand, before: before)
                }
                ArmadorLog.output.warning("""
                ⚠︎ axe hinge \(step.axeSubcommand) gave up waiting for the display, but the posture reads \
                \(now.summary); going on
                """)
            }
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

    /// The poses to send, in order, to leave the device in `pose`.
    ///
    /// The pose alone, unless a display other than the active one is lit. In that state, which an erase
    /// and boot leaves, `axe hinge` was observed to wait out its 8 s for a switch that never came when
    /// sent the pose the device is already in, while a move to the other pose took, and a move back left
    /// one display lit. So the device is first moved away from its current pose and back, then to `pose`
    /// when that is the other one.
    ///
    /// - Parameters:
    ///   - pose: The pose to set.
    ///   - before: The posture read before the fold, nil when it could not be read.
    /// - Returns: One to three poses, the last always `pose`.
    public static func hingeSequence(for pose: ShowcaseHingePose, before: ShowcasePosture?) -> [ShowcaseHingePose] {
        guard let before, before.litInactiveDisplay != nil,
              let current = ShowcaseHingePose.allCases.first(where: { before.matches($0) }) else {
            return [pose]
        }
        let settle = [current.opposite, current]
        return pose == current ? settle : settle + [pose]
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
