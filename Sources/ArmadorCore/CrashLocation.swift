//
//  CrashLocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Where a crashed process ran: on this Mac, or inside a simulator.
///
/// A crash report carries no simulator runtime version, so a simulator is named by the platform the
/// report's metadata gives (`platform` 7 is the iOS simulator, 12 the visionOS one, …).
public enum CrashLocation: Sendable, Equatable, Hashable {
    /// A process of this Mac.
    case mac
    /// A process inside a simulator of `platform` (`iOS`, `visionOS`, …; `unknown` when unnamed).
    case simulator(platform: String)

    /// The simulator platforms by the metadata's `platform` number (Mach-O's platform values).
    static let simulatorPlatforms: [Int: String] = [7: "iOS", 8: "tvOS", 9: "watchOS", 12: "visionOS"]

    /// How the report says where the process ran: "this Mac" or "simulator (iOS)".
    public var label: String {
        switch self {
        case .mac:
            "this Mac"
        case let .simulator(platform):
            "simulator (\(platform))"
        }
    }

    /// Whether the process ran inside a simulator.
    public var isSimulator: Bool {
        self != .mac
    }

    /// The location of a process at `path` whose metadata names `platform`: a simulator when the path
    /// sits in a simulator device's or runtime's folder, or the platform number is a simulator's.
    static func of(path: String, platform: Int?) -> CrashLocation {
        if let platform, let name = simulatorPlatforms[platform] {
            return .simulator(platform: name)
        }
        if path.contains("/CoreSimulator/Devices/") || path.contains(".simruntime/") {
            return .simulator(platform: "unknown")
        }
        return .mac
    }
}
