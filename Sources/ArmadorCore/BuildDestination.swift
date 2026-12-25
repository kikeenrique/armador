//
//  BuildDestination.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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
    /// The architecture armador runs on, as a `-destination` names it: `arm64` or `x86_64`.
    public static var hostArchitecture: String {
        #if arch(x86_64)
            "x86_64"
        #else
            "arm64"
        #endif
    }

    /// The mise `[env]` variable holding a platform's build destination, or nil for a platform whose
    /// destination is composed from the resolved simulator UDID instead (every simulator platform).
    public static func environmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .macOS:
            "DEST_MACOS"
        case .iOS,
             .visionOS,
             .watchOS,
             .tvOS:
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

    /// `generic/platform=<OS>` — any device of `platform`, for `armador build --generic-device`: it
    /// compiles the device slice, and needs no simulator, so none is resolved or booted for it. Throws
    /// ``BuildDestinationError/noGenericDevice(platform:)`` for macOS, whose build already targets the Mac.
    public static func genericDeviceDestination(for platform: Platform) throws(BuildDestinationError) -> String {
        switch platform {
        case .iOS:
            "generic/platform=iOS"
        case .visionOS:
            "generic/platform=visionOS"
        case .watchOS:
            "generic/platform=watchOS"
        case .tvOS:
            "generic/platform=tvOS"
        case .macOS:
            throw BuildDestinationError.noGenericDevice(platform: platform.rawValue)
        }
    }

    /// The macOS destination used when `DEST_MACOS` is unset or empty: the host Mac's architecture.
    public static func defaultMacDestination(architecture: String = hostArchitecture) -> String {
        "platform=macOS,arch=\(architecture)"
    }

    /// Resolve the `-destination` string for `platform`: the UDID form for a simulator platform,
    /// `DEST_MACOS` from the environment for macOS, else ``defaultMacDestination(architecture:)``.
    /// Throws if a simulator platform was asked for without a resolved UDID.
    public static func resolve(_ platform: Platform,
                               simulatorUDID: String?,
                               environment: [String: String] = ProcessInfo.processInfo.environment,
                               hostArchitecture: String = hostArchitecture) throws -> String {
        if let variable = environmentVariable(for: platform) {
            guard let value = environment[variable], !value.isEmpty else {
                return defaultMacDestination(architecture: hostArchitecture)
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
