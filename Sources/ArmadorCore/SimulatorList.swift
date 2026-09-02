//
//  SimulatorList.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Device resolution for the run/shot tasks (from mise/lib/sim-version.sh `sim_udid_for`): the UDID of
//  a named device on the PINNED `SIM_OS_VERSION` runtime — so installs land on the pinned runtime, not
//  whichever same-named device is booted on a newer one (e.g. the 27.0 Apple Vision Pro). `simctl list
//  devices` groups output under `-- <platform> <version> --` headers (a runtime-identifier filter
//  argument does not work), so the parse scopes to that section. Device names and the runtime version
//  stay the mise `[env]` single source of truth (SIM_DEVICE_IOS / SIM_DEVICE_VISIONOS /
//  SIM_OS_VERSION). Parsing is pure and unit-testable.
//
//  Also resolves what CREATING that device needs (TASK-0025 — the per-worktree device name means the
//  device may simply not exist yet): the `simctl` device-type and runtime IDENTIFIERS behind the
//  human names in `[env]`. `SimulatorTarget` is the one place the four `[env]` reads (name, model,
//  section heading, runtime version) are gathered, so the erase / boot / ensure arms can't drift.
//

import Foundation
import ReleaseCore

/// A platform's canonical simulator, as configured in mise.toml `[env]`: the per-worktree device
/// NAME to target, the device TYPE (model) to create it from, and the pinned runtime it lives on.
public struct SimulatorTarget: Equatable, Sendable {
    /// `SIM_DEVICE_IOS` / `SIM_DEVICE_VISIONOS` — the worktree-suffixed name, e.g.
    /// `iPhone 17 Pro (exampleapp-1-first)`.
    public let device: String
    /// `SIM_DEVICE_TYPE_IOS` / `SIM_DEVICE_TYPE_VISIONOS` — the model, e.g. `iPhone 17 Pro`. What the
    /// snapshot corpus is pinned to, and what `simctl create` needs.
    public let deviceType: String
    /// The heading `simctl list` groups this platform under (`iOS` / `visionOS`).
    public let heading: String
    /// `SIM_OS_VERSION` — never `latest`.
    public let osVersion: String

    public init(device: String, deviceType: String, heading: String, osVersion: String) {
        self.device = device
        self.deviceType = deviceType
        self.heading = heading
        self.osVersion = osVersion
    }
}

public enum SimulatorTargetError: Error, CustomStringConvertible, Equatable {
    case noSimulator(platform: String)

    public var description: String {
        switch self {
        case let .noSimulator(platform):
            "\(platform) has no simulator"
        }
    }
}

public enum SimulatorList {
    /// The mise `[env]` variable holding a platform's canonical simulator device name (nil for macOS —
    /// no simulator).
    public static func deviceEnvironmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "SIM_DEVICE_IOS"
        case .visionOS:
            "SIM_DEVICE_VISIONOS"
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
        case .macOS:
            nil
        }
    }

    /// The UDID of `device` in the `-- <heading> <osVersion> --` section of `simctl list devices
    /// available` output, or nil if that device/runtime pair doesn't exist.
    public static func udid(ofDevice device: String,
                            heading: String,
                            osVersion: String,
                            inListOutput output: String) -> String? {
        var inSection = false
        for line in output.split(separator: "\n", omittingEmptySubsequences: false) {
            if line.hasPrefix("-- ") {
                inSection = line.hasPrefix("-- \(heading) \(osVersion) --")
                continue
            }
            guard inSection, line.contains("\(device) (") else {
                continue
            }
            if let range = line.range(of: "[0-9A-F-]{36}", options: .regularExpression) {
                return String(line[range])
            }
        }
        return nil
    }

    /// The mise `[env]` variable holding a platform's canonical simulator device TYPE — the model the
    /// named device is created from (nil for macOS).
    public static func deviceTypeEnvironmentVariable(for platform: Platform) -> String? {
        switch platform {
        case .iOS:
            "SIM_DEVICE_TYPE_IOS"
        case .visionOS:
            "SIM_DEVICE_TYPE_VISIONOS"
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
              let heading = listHeading(for: platform) else {
            throw SimulatorTargetError.noSimulator(platform: platform.rawValue)
        }
        return try SimulatorTarget(device: require(deviceVariable, in: environment),
                                   deviceType: require(typeVariable, in: environment),
                                   heading: heading,
                                   osVersion: require("SIM_OS_VERSION", in: environment))
    }

    private static func require(_ variable: String, in environment: [String: String]) throws -> String {
        guard let value = environment[variable], !value.isEmpty else {
            throw BuildDestinationError.missing(variable: variable)
        }
        return value
    }

    /// The `SimDeviceType` identifier whose display name is EXACTLY `name`, from `simctl list
    /// devicetypes` output (`iPhone 17 Pro (com.apple.…SimDeviceType.iPhone-17-Pro)`).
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
    /// output (`visionOS 26.5 (26.5 - 23O470) - com.apple.…SimRuntime.xrOS-26-5`). Note the identifier
    /// is NOT derivable from the heading — visionOS runtimes are still `xrOS-*` — which is why this
    /// reads it off the list instead of composing it.
    public static func runtimeIdentifier(heading: String,
                                         osVersion: String,
                                         inRuntimesOutput output: String) -> String? {
        for line in output.split(separator: "\n") {
            let entry = line.trimmingCharacters(in: .whitespaces)
            guard entry.hasPrefix("\(heading) \(osVersion) (") else {
                continue
            }
            if let range = entry.range(of: "com\\.apple\\.CoreSimulator\\.SimRuntime\\.[A-Za-z0-9.-]+",
                                       options: .regularExpression) {
                return String(entry[range])
            }
        }
        return nil
    }
}
