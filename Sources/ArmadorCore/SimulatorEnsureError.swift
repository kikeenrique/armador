//
//  SimulatorEnsureError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Why `SimulatorEnsure` refused to resolve or create the canonical device. Both cases stop the run
/// rather than let `simctl create` add a second device of the same name, which it allows and which
/// later fails a run with "multiple devices matched" (gotchas § *`simctl create` allows DUPLICATE
/// device names*).
public enum SimulatorEnsureError: Error, CustomStringConvertible, Equatable {
    /// The device exists on the pinned runtime but `simctl list devices available` does not list it.
    case presentButUnavailable(SimulatorDevice)
    /// More than one device on the pinned runtime carries the name.
    case duplicateName(name: String, devices: [SimulatorDevice])

    public var description: String {
        switch self {
        case let .presentButUnavailable(device):
            """
            simulator \(device.summary) exists but is not listed as available — NOT creating a \
            second device with the same name. Next step: re-run once CoreSimulator settles; \
            if it stays unavailable, delete it (`xcrun simctl delete \(device.udid)`) and re-run, and \
            armador creates it fresh.
            """
        case let .duplicateName(name, devices):
            """
            \(devices.count) simulators are named '\(name)' — a name must resolve to ONE device:
            \(devices.map { "  • \($0.summary)" }.joined(separator: "\n"))
            Next step: keep one and delete the others with `xcrun simctl delete <udid>`, then re-run.
            """
        }
    }
}
