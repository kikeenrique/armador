//
//  SimulatorFoldError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Why ``SimulatorFold/set(_:udid:)`` stopped the run.
public enum SimulatorFoldError: Error, CustomStringConvertible, Equatable {
    /// `axe hinge` returned, but `axe posture --json` reports another display active.
    case didNotTake(subcommand: String, activeRole: String, expectedRole: String)
    /// `axe hinge` failed — AXe's wait for the display ran out (AXe printed why above).
    case hingeFailed(subcommand: String, before: String)

    public var description: String {
        switch self {
        case let .didNotTake(subcommand, activeRole, expectedRole):
            """
            the fold did not take: after `axe hinge \(subcommand)` the active display is \
            '\(activeRole)', not '\(expectedRole)'
            """
        case let .hingeFailed(subcommand, before):
            """
            the fold did not take: `axe hinge \(subcommand)` failed (posture before: \(before)). The device \
            is left booted; read it with `axe posture --json`, and if its display still does not switch, the \
            owner shuts the simulator down and boots it again
            """
        }
    }
}
