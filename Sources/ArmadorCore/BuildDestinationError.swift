//
//  BuildDestinationError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

public enum BuildDestinationError: Error, CustomStringConvertible, Equatable {
    case missing(variable: String)
    case unresolvedSimulator(platform: String)

    public var description: String {
        switch self {
        case let .missing(variable):
            """
            environment variable \(variable) is not set — it is defined in mise.toml [env]; \
            run through `mise run build …` (or export it for a direct invocation)
            """
        case let .unresolvedSimulator(platform):
            """
            no \(platform) simulator UDID was resolved — destinations for simulators are UDID-based, \
            so `SimulatorEnsure` has to resolve or create the device first
            """
        }
    }
}
