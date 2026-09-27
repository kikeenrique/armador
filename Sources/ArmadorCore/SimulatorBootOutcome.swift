//
//  SimulatorBootOutcome.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// What a `simctl boot` call amounted to, as classified by ``SimulatorBootPlan`` (TC-114).
public enum SimulatorBootOutcome: Equatable, Sendable {
    /// `simctl boot` exited 0 — this run started the device.
    case booted
    /// `simctl boot` refused because the device was ALREADY booted — the success a boot is for.
    case alreadyBooted
    /// Any other non-zero exit — the device did not boot and waiting on it would never end.
    case failed
}
