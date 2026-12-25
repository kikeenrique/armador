//
//  SimulatorPins.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The canonical simulator runtime and device types `mise.toml` pins, read from its `[env]` text as
/// written — never from the process environment, so a one-off override cannot leak into a generated
/// document.
public struct SimulatorPins: Equatable, Sendable {
    /// `SIM_OS_VERSION` — the iOS and visionOS simulator runtime version; nil when the app has no
    /// simulator platform.
    public let osVersion: String?
    /// `SIM_DEVICE_TYPE_IOS`; nil when the app does not ship on iOS.
    public let iOSDeviceType: String?
    /// `SIM_DEVICE_TYPE_VISIONOS`; nil when the app does not ship on visionOS.
    public let visionOSDeviceType: String?
    /// `SIM_OS_VERSION_WATCHOS` — the watch's own runtime version; nil when the app has no watch.
    public let watchOSVersion: String?
    /// `SIM_DEVICE_TYPE_WATCHOS`; nil when the app has no watch.
    public let watchOSDeviceType: String?
    /// `SIM_OS_VERSION_TVOS` — the TV's own runtime version; nil when the app has no tvOS.
    public let tvOSVersion: String?
    /// `SIM_DEVICE_TYPE_TVOS`; nil when the app has no tvOS.
    public let tvOSDeviceType: String?

    /// Read the pins from `text`, the contents of `mise.toml`. Only the pins the app's `platforms` run
    /// on are required and read: an app without visionOS need not pin a visionOS device type.
    public init(miseToml text: String, platforms: [Platform] = AppPlatforms.declared) throws(TestMatrixProblem) {
        let sharesPin = platforms.contains { SimulatorList.runtimeEnvironmentVariable(for: $0) == "SIM_OS_VERSION" }
        osVersion = try sharesPin ? Self.value("SIM_OS_VERSION", in: text) : nil
        iOSDeviceType = try platforms.contains(.iOS) ? Self.value("SIM_DEVICE_TYPE_IOS", in: text) : nil
        visionOSDeviceType = try platforms.contains(.visionOS)
            ? Self.value("SIM_DEVICE_TYPE_VISIONOS", in: text) : nil
        let hasWatch = platforms.contains(.watchOS)
        watchOSVersion = try hasWatch ? Self.value("SIM_OS_VERSION_WATCHOS", in: text) : nil
        watchOSDeviceType = try hasWatch ? Self.value("SIM_DEVICE_TYPE_WATCHOS", in: text) : nil
        let hasTV = platforms.contains(.tvOS)
        tvOSVersion = try hasTV ? Self.value("SIM_OS_VERSION_TVOS", in: text) : nil
        tvOSDeviceType = try hasTV ? Self.value("SIM_DEVICE_TYPE_TVOS", in: text) : nil
    }

    /// The value `key = "…"` gives: the template's `default(value='…')`, or the quoted literal.
    static func value(_ key: String, in text: String) throws(TestMatrixProblem) -> String {
        for line in text.split(separator: "\n") {
            let trimmed = line.drop(while: \.isWhitespace)
            guard trimmed.hasPrefix("\(key) "), let equals = trimmed.firstIndex(of: "=") else {
                continue
            }
            let assigned = trimmed[trimmed.index(after: equals)...].drop(while: \.isWhitespace)
            if let start = assigned.range(of: "default(value='"),
               let end = assigned[start.upperBound...].firstIndex(of: "'") {
                return String(assigned[start.upperBound ..< end])
            }
            if assigned.hasPrefix("\""), let end = assigned.dropFirst().firstIndex(of: "\"") {
                return String(assigned.dropFirst()[..<end])
            }
        }
        throw .unreadable(path: "mise.toml", reason: "no `\(key) = …` in [env]")
    }

    /// What a test of `platform` runs on; `?` for a pin the app's platforms did not require.
    public func testedOn(_ platform: Platform) -> String {
        switch platform {
        case .iOS:
            "iOS \(osVersion ?? "?") simulator (\(iOSDeviceType ?? "?"))"
        case .macOS:
            "macOS on the host Mac (no simulator)"
        case .visionOS:
            "visionOS \(osVersion ?? "?") simulator (\(visionOSDeviceType ?? "?"))"
        case .watchOS:
            "watchOS \(watchOSVersion ?? "?") simulator (\(watchOSDeviceType ?? "?")), paired with an iPhone"
        case .tvOS:
            "tvOS \(tvOSVersion ?? "?") simulator (\(tvOSDeviceType ?? "?"))"
        }
    }
}
