//
//  SimulatorList.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Pure parsing of `simctl list` output: the UDID of a named device on the pinned `SIM_OS_VERSION`
/// runtime, and the device-type and runtime identifiers that creating it needs.
///
/// Scoped to the runtime's `-- <platform> <version> --` section, so an install never lands on a
/// same-named device of another runtime (`simctl` takes no runtime filter). The `[env]` reads are
/// gathered once in ``SimulatorTarget``, so the erase, boot and ensure arms cannot drift.
public enum SimulatorList {
    /// The mise `[env]` variable holding a platform's canonical simulator device name (nil for macOS —
    /// no simulator).
    public static func deviceEnvironmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "SIM_DEVICE_IOS"
        case .visionOS:
            "SIM_DEVICE_VISIONOS"
        case .watchOS:
            "SIM_DEVICE_WATCHOS"
        case .tvOS:
            "SIM_DEVICE_TVOS"
        case .macOS:
            nil
        }
    }

    /// The platform heading `simctl list devices` groups under (`-- iOS 26.5 --`).
    public static func listHeading(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "iOS"
        case .visionOS:
            "visionOS"
        case .watchOS:
            "watchOS"
        case .tvOS:
            "tvOS"
        case .macOS:
            nil
        }
    }

    /// The mise `[env]` variable pinning a platform's simulator runtime version (nil for macOS).
    ///
    /// iOS and visionOS share `SIM_OS_VERSION`, because Apple versions them together. watchOS and tvOS
    /// runtimes can differ in version from the iOS one an Xcode ships, so each has a pin of its own that
    /// never falls back to `SIM_OS_VERSION`. A platform that gains its own pin later is one more case here.
    public static func runtimeEnvironmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .iOS,
             .visionOS:
            "SIM_OS_VERSION"
        case .watchOS:
            "SIM_OS_VERSION_WATCHOS"
        case .tvOS:
            "SIM_OS_VERSION_TVOS"
        case .macOS:
            nil
        }
    }

    /// The UDID of the device named EXACTLY `device` in the `-- <heading> <osVersion> --` section of
    /// `simctl list devices available` output, or nil if that device/runtime pair doesn't exist.
    ///
    /// Exact, not `contains`: `Clone 1 of <name>` and `<name> (clone)` are other devices. When
    /// several devices share the name this returns the first — ``SimulatorEnsurePlan`` is what refuses
    /// that ambiguity; this lookup only answers "which UDID is listed under that name".
    public static func udid(ofDevice device: String,
                            heading: String,
                            osVersion: String,
                            inListOutput output: String) -> String? {
        devices(heading: heading, osVersion: osVersion, inListOutput: output)
            .first { $0.name == device }?
            .udid
    }

    /// The mise `[env]` variable holding a platform's canonical simulator device TYPE — the model the
    /// named device is created from (nil for macOS).
    public static func deviceTypeEnvironmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "SIM_DEVICE_TYPE_IOS"
        case .visionOS:
            "SIM_DEVICE_TYPE_VISIONOS"
        case .watchOS:
            "SIM_DEVICE_TYPE_WATCHOS"
        case .tvOS:
            "SIM_DEVICE_TYPE_TVOS"
        case .macOS:
            nil
        }
    }

    /// Gather `platform`'s canonical simulator from the environment. Throws `SimulatorTargetError` for
    /// macOS (no simulator) and `BuildDestinationError.missing` for an absent/empty `[env]` variable —
    /// the same diagnostic every other destination read gives.
    public static func target(for platform: Platform,
                              environment: [String: String]) throws -> SimulatorTarget {
        guard let deviceVariable = deviceEnvironmentVariable(for: platform),
              let typeVariable = deviceTypeEnvironmentVariable(for: platform),
              let runtimeVariable = runtimeEnvironmentVariable(for: platform),
              let heading = listHeading(for: platform) else {
            throw SimulatorTargetError.noSimulator(platform: platform.rawValue)
        }
        return try SimulatorTarget(device: require(deviceVariable, in: environment),
                                   deviceType: require(typeVariable, in: environment),
                                   heading: heading,
                                   osVersion: requireRuntime(runtimeVariable, for: platform, in: environment),
                                   runtimeVariable: runtimeVariable)
    }

    /// The runtime pin, or a stop line naming it. A platform with its own pin is told that the shared
    /// `SIM_OS_VERSION` does not stand in for it.
    static func requireRuntime(_ variable: String,
                               for platform: Platform,
                               in environment: [String: String]) throws -> String {
        guard variable != "SIM_OS_VERSION" else {
            return try require(variable, in: environment)
        }
        guard let value = environment[variable], !value.isEmpty else {
            throw BuildDestinationError.missingRuntimePin(variable: variable,
                                                          heading: listHeading(for: platform) ?? platform.rawValue)
        }
        return value
    }

    static func require(_ variable: String, in environment: [String: String]) throws -> String {
        guard let value = environment[variable], !value.isEmpty else {
            throw BuildDestinationError.missing(variable: variable)
        }
        return value
    }

    /// The `SimDeviceType` identifier whose display name is EXACTLY `name`, from `simctl list
    /// devicetypes` output (`iPhone 18 Pro (com.apple.…SimDeviceType.iPhone-18-Pro)`).
    ///
    /// The match must be exact, not a prefix: `Apple Vision Pro` and `Apple Vision Pro (at
    /// 2732x2048)` are two DIFFERENT models (`Apple-Vision-Pro-4K` vs `Apple-Vision-Pro`), and
    /// picking the wrong one would change the render — the snapshot corpus is pinned to the model.
    /// The name itself can contain parentheses, so the identifier is taken from the LAST group.
    public static func deviceTypeIdentifier(named name: String, inDeviceTypesOutput output: String) -> String? {
        for line in output.split(separator: "\n") {
            let entry = line.trimmingCharacters(in: .whitespaces)
            guard entry.hasSuffix(")"), let open = entry.range(of: " (", options: .backwards) else {
                continue
            }
            guard entry[entry.startIndex ..< open.lowerBound] == name else {
                continue
            }
            let identifier = entry[open.upperBound ..< entry.index(before: entry.endIndex)]
            return identifier.hasPrefix("com.apple.CoreSimulator.SimDeviceType.") ? String(identifier) : nil
        }
        return nil
    }

    /// The `SimRuntime` identifier for `heading` + `osVersion`, from `simctl list runtimes available`
    /// output (`visionOS 26.5 (26.5 - 23O470) - com.apple.…SimRuntime.xrOS-26-5`). Read off the list,
    /// not composed, because it does not follow the heading: visionOS runtimes are `xrOS-*`.
    public static func runtimeIdentifier(heading: String,
                                         osVersion: String,
                                         inRuntimesOutput output: String) -> String? {
        runtimeIdentifiers(heading: heading, osVersion: osVersion, inRuntimesOutput: output).first
    }

    /// Every `SimRuntime` identifier for `heading` + `osVersion`, in listed order.
    ///
    /// One version can be installed more than once: beside the general runtime, Xcode may carry one
    /// built for a single device family (`iOS-27-2-iPhone19-4`), which refuses any other model with
    /// "Incompatible device". Creating a device therefore tries each in turn.
    public static func runtimeIdentifiers(heading: String,
                                          osVersion: String,
                                          inRuntimesOutput output: String) -> [String] {
        output.split(separator: "\n").compactMap { line in
            let entry = line.trimmingCharacters(in: .whitespaces)
            guard entry.hasPrefix("\(heading) \(osVersion) ("),
                  let range = entry.range(of: "com\\.apple\\.CoreSimulator\\.SimRuntime\\.[A-Za-z0-9.-]+",
                                          options: .regularExpression) else {
                return nil
            }
            return String(entry[range])
        }
    }
}
