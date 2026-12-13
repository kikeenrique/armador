//
//  SimulatorResetDecisionError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Why `armador sim-reset` cannot decide on a reset.
public enum SimulatorResetDecisionError: Error, CustomStringConvertible, Equatable {
    /// `--full` and `--light` were both given.
    case bothFlags
    /// The platform has no simulator to reset.
    case noSimulator(Platform)

    public var description: String {
        switch self {
        case .bothFlags:
            "--full and --light exclude each other; give one or neither"
        case let .noSimulator(platform):
            "\(platform.rawValue) has no simulator — nothing to reset"
        }
    }
}
