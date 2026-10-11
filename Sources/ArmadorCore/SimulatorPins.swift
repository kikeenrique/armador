//
//  SimulatorPins.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The simulator the test lanes run on, read from `mise.toml` `[env]` as written — the default each
//  `{{ env.X | default(value='…') }}` template falls back to, or a plain quoted value — never from
//  the process environment, so a one-off override cannot leak into a generated document. macOS has no
//  simulator: its tests run on the host Mac (`DEST_MACOS`).
//

import ReleaseCore

/// The canonical simulator runtime and device types `mise.toml` pins.
public struct SimulatorPins: Equatable, Sendable {
    /// `SIM_OS_VERSION` — the iOS and visionOS simulator runtime version.
    public let osVersion: String
    /// `SIM_DEVICE_TYPE_IOS`.
    public let iOSDeviceType: String
    /// `SIM_DEVICE_TYPE_VISIONOS`.
    public let visionOSDeviceType: String

    /// Read the pins from `text`, the contents of `mise.toml`.
    public init(miseToml text: String) throws(TestMatrixProblem) {
        osVersion = try Self.value("SIM_OS_VERSION", in: text)
        iOSDeviceType = try Self.value("SIM_DEVICE_TYPE_IOS", in: text)
        visionOSDeviceType = try Self.value("SIM_DEVICE_TYPE_VISIONOS", in: text)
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

    /// What a test of `platform` runs on.
    public func testedOn(_ platform: Platform) -> String {
        switch platform {
        case .iOS:
            "iOS \(osVersion) simulator (\(iOSDeviceType))"
        case .macOS:
            "macOS on the host Mac (no simulator)"
        case .visionOS:
            "visionOS \(osVersion) simulator (\(visionOSDeviceType))"
        }
    }
}
