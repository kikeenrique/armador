//
//  SimulatorEnsureDecision.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// What `SimulatorEnsure` does next with the canonical device, as decided by
/// ``SimulatorEnsurePlan``.
public enum SimulatorEnsureDecision: Equatable, Sendable {
    /// Exactly one available device carries the name — use it.
    case use(udid: String)
    /// No AVAILABLE device carries the name: list again WITHOUT the `available` filter before
    /// concluding it is missing (a device can be momentarily unlisted right after a reset or boot).
    case recheckUnfiltered
    /// No device at all carries the name on the pinned runtime — `simctl create` it.
    case create
}
