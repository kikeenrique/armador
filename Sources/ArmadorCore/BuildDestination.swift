//
//  BuildDestination.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// Resolves a platform's canonical build and test `-destination` — the simulator or the host Mac,
/// unlike `Platform.archiveDestination`'s generic device destinations.
///
/// A simulator is addressed by UDID, never by name: `simctl create` accepts a duplicate name, and a
/// name-based destination then fails with "multiple devices matched" before any test runs. Which
/// device the UDID names still derives from `mise.toml` `[env]`. See `specs/build-and-commands.md`
/// § Hard rules.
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
