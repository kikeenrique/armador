//
//  SimulatorEnsureError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// Why `SimulatorEnsure` refused to resolve OR create the canonical device (TC-80). Both cases are
/// the alternative to `simctl create` silently adding a second device with the same name — which it
/// does not reject — and the run later dying with "multiple devices matched" and zero tests run
/// (gotchas § *`simctl create` allows DUPLICATE device names*).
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
            second device with the same name (TC-80). Next step: re-run once CoreSimulator settles; \
            if it stays unavailable, delete it (`xcrun simctl delete \(device.udid)`) and re-run, and \
            armador creates it fresh.
            """
        case let .duplicateName(name, devices):
            """
            \(devices.count) simulators are named '\(name)' — a name must resolve to ONE device \
            (TC-70/TC-80):
            \(devices.map { "  • \($0.summary)" }.joined(separator: "\n"))
            Next step: keep one and delete the others with `xcrun simctl delete <udid>`, then re-run.
            """
        }
    }
}
