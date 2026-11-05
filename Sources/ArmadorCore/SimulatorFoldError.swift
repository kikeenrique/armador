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

    public var description: String {
        switch self {
        case let .didNotTake(subcommand, activeRole, expectedRole):
            """
            the fold did not take: after `axe hinge \(subcommand)` the active display is \
            '\(activeRole)', not '\(expectedRole)'
            """
        }
    }
}
