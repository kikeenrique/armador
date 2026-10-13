//
//  SimulatorEnsurePlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The pure decision behind `SimulatorEnsure` (TC-80): given the devices `simctl` lists on the pinned
//  runtime, use / re-check / create — or fail loudly. Three weaknesses of the old inline check are
//  closed here: a miss in the `available`-filtered list is no longer taken as "missing" (the caller
//  re-lists without the filter), a device that turns up only unfiltered is reported instead of
//  shadowed by a same-named `simctl create`, and two devices with the name are an error naming both.
//  Name matching is exact (``SimulatorDevice/name``), so `Clone 1 of <name>` / `<name> (clone)` never
//  count as the device.
//

import Foundation
import ReleaseCore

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
