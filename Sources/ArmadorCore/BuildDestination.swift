//
//  BuildDestination.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Resolves a platform's canonical build/test `-destination`.
//
//  SIMULATORS are addressed BY UDID — `platform=iOS Simulator,id=<udid>` — never by device name
//  (TC-55). `simctl create` happily creates a SECOND device with an existing name, and a name-based
//  destination then dies with *"multiple devices matched the request"* before a single test runs; the
//  UDID `SimulatorEnsure` already resolved (or just created) cannot be ambiguous. WHICH device that
//  UDID belongs to still comes from the mise.toml `[env]` single source of truth (SIM_DEVICE_* +
//  SIM_DEVICE_TYPE_* + SIM_OS_VERSION), so a device/runtime bump still ripples from one line there;
//  only the wire format changed. No `OS=` is needed (or wanted) alongside `id=`.
//
//  macOS has no simulator, so it keeps reading its destination from `[env]` (DEST_MACOS). Distinct
//  from `Platform.archiveDestination` (generic device destinations for archiving) — builds target the
//  canonical simulator / host Mac.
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
            (TC-55), so `SimulatorEnsure` has to resolve or create the device first
            """
        }
    }
}

public enum BuildDestination {
    /// The mise `[env]` variable holding a platform's build destination, or nil for a platform whose
    /// destination is composed from the resolved simulator UDID instead (iOS / visionOS).
    public static func environmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .macOS:
            "DEST_MACOS"
        case .iOS,
             .visionOS:
            nil
        }
    }

    /// `platform=<heading> Simulator,id=<udid>` — the unambiguous simulator destination. Nil for
    /// macOS (no simulator).
    public static func simulatorDestination(for platform: Platform, udid: String) -> String? {
        guard let heading = SimulatorList.listHeading(for: platform) else {
            return nil
        }
        return "platform=\(heading) Simulator,id=\(udid)"
    }

    /// Resolve the `-destination` string for `platform`: the UDID form for a simulator platform,
    /// `DEST_MACOS` from the environment for macOS. Throws if the macOS variable is absent or empty,
    /// or if a simulator platform was asked for without a resolved UDID.
    public static func resolve(_ platform: Platform,
                               simulatorUDID: String?,
                               environment: [String: String] = ProcessInfo.processInfo.environment) throws -> String {
        if let variable = environmentVariable(for: platform) {
            guard let value = environment[variable], !value.isEmpty else {
                throw BuildDestinationError.missing(variable: variable)
            }
            return value
        }
        guard let simulatorUDID,
              let destination = simulatorDestination(for: platform, udid: simulatorUDID) else {
            throw BuildDestinationError.unresolvedSimulator(platform: platform.rawValue)
        }
        return destination
    }
}
