//
//  SimulatorEnsurePlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The pure decision behind `SimulatorEnsure`: given the devices `simctl` lists on the pinned runtime,
/// use, re-check or create the worktree's device — or fail loudly.
///
/// A miss in the `available` list is re-checked unfiltered, so an unavailable device is reported rather
/// than shadowed by a same-named `simctl create`, and two devices with the name are an error naming
/// both. Names match exactly, so `Clone 1 of <name>` and `<name> (clone)` never count.
public enum SimulatorEnsurePlan {
    /// First pass, over the pinned section of `simctl list devices available`.
    ///
    /// - Returns: ``SimulatorEnsureDecision/use(udid:)`` for exactly one match, otherwise
    ///   ``SimulatorEnsureDecision/recheckUnfiltered`` — a miss here never means "create".
    /// - Throws: ``SimulatorEnsureError/duplicateName(name:devices:)`` when the name is listed twice.
    public static func decide(device: String,
                              availableDevices: [SimulatorDevice]) throws -> SimulatorEnsureDecision {
        let available = availableDevices.filter { $0.name == device }
        if available.count > 1 {
            throw SimulatorEnsureError.duplicateName(name: device, devices: available)
        }
        if let only = available.first {
            return .use(udid: only.udid)
        }
        return .recheckUnfiltered
    }

    /// Second pass, after a ``SimulatorEnsureDecision/recheckUnfiltered``: over the pinned section
    /// of the UNFILTERED `simctl list devices`. Any match here is a device the available list did not
    /// carry, so it is reported rather than shadowed by a same-named create.
    ///
    /// - Returns: ``SimulatorEnsureDecision/create`` only when no device carries the name at all.
    /// - Throws: ``SimulatorEnsureError`` for a present-but-unavailable device or a duplicated name.
    public static func decideAfterRecheck(device: String,
                                          allDevices: [SimulatorDevice]) throws -> SimulatorEnsureDecision {
        let present = allDevices.filter { $0.name == device }
        switch present.count {
        case 0:
            return .create
        case 1:
            throw SimulatorEnsureError.presentButUnavailable(present[0])
        default:
            throw SimulatorEnsureError.duplicateName(name: device, devices: present)
        }
    }
}
