//
//  SimulatorBootOutcome.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// What a `simctl boot` call amounted to, as classified by ``SimulatorBootPlan``.
public enum SimulatorBootOutcome: Equatable, Sendable {
    /// `simctl boot` exited 0 — this run started the device.
    case booted
    /// `simctl boot` refused because the device was ALREADY booted — the success a boot is for.
    case alreadyBooted
    /// Any other non-zero exit — the device did not boot and waiting on it would never end.
    case failed
}
