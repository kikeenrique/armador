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
    /// A platform whose runtime has its own pin (watchOS, tvOS) was run without it.
    case missingRuntimePin(variable: String, heading: String)
    /// `--generic-device` was asked for a platform that has no device slice apart from the build it
    /// already gets (macOS).
    case noGenericDevice(platform: String)

    public var description: String {
        switch self {
        case let .noGenericDevice(platform):
            "--generic-device is for a platform built on a simulator; \(platform) already builds for this Mac"
        case let .missingRuntimePin(variable, heading):
            """
            \(variable) is not set — a \(heading) simulator needs its own runtime pin in mise.toml [env] \
            (\(heading) versions are not iOS's, so SIM_OS_VERSION does not stand in)
            """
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
