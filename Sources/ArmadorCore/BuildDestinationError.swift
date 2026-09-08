//
//  BuildDestinationError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
            no \(platform) simulator UDID was resolved — destinations for simulators are UDID-based \
            (TC-70), so `SimulatorEnsure` has to resolve or create the device first
            """
        }
    }
}
