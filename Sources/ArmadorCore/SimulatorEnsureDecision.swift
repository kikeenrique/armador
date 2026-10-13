//
//  SimulatorEnsureDecision.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// What `SimulatorEnsure` does next with the canonical device, as decided by
/// ``SimulatorEnsurePlan`` (TC-80).
public enum SimulatorEnsureDecision: Equatable, Sendable {
    /// Exactly one available device carries the name — use it.
    case use(udid: String)
    /// No AVAILABLE device carries the name: list again WITHOUT the `available` filter before
    /// concluding it is missing (a device can be momentarily unlisted right after a reset or boot).
    case recheckUnfiltered
    /// No device at all carries the name on the pinned runtime — `simctl create` it.
    case create
}
