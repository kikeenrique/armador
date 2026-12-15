//
//  WatchCompanion.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The iPhone simulator a checkout's watch simulator pairs with, as the app chooses in `mise.toml`
/// `[env]`.
///
/// With `SIM_DEVICE_WATCHOS_PHONE` set, the companion is a phone of its own under that name, created
/// like any checkout device from `SIM_DEVICE_TYPE_IOS` on `SIM_OS_VERSION`, so the iPhone the iOS runs
/// use stays unpaired. Unset, the companion is the checkout's own iPhone, `SIM_DEVICE_IOS`.
public enum WatchCompanion {
    /// Which phone the app chose.
    public enum Source: Equatable, Sendable {
        /// A phone of its own, named by ``WatchCompanion/phoneVariable``.
        case dedicated
        /// The checkout's iPhone, `SIM_DEVICE_IOS`.
        case checkoutIPhone

        /// How a log line names the choice.
        public var summary: String {
            switch self {
            case .dedicated:
                "a dedicated phone (\(WatchCompanion.phoneVariable))"
            case .checkoutIPhone:
                "the checkout's iPhone (SIM_DEVICE_IOS)"
            }
        }
    }

    /// The `[env]` variable naming a dedicated companion phone.
    public static let phoneVariable = "SIM_DEVICE_WATCHOS_PHONE"

    /// The companion phone's simulator and where the choice came from. Throws as
    /// ``SimulatorList/target(for:environment:)`` does for a missing iOS variable.
    public static func target(environment: [String: String]) throws -> (target: SimulatorTarget, source: Source) {
        guard let dedicated = environment[phoneVariable], !dedicated.isEmpty else {
            return try (SimulatorList.target(for: .iOS, environment: environment), .checkoutIPhone)
        }
        // The iOS reading with only the name swapped: the same device type and runtime pins apply.
        let phone = try SimulatorList.target(for: .iOS,
                                             environment: environment.merging([
                                                 "SIM_DEVICE_IOS": dedicated
                                             ]) { _, new in new })
        return (phone, .dedicated)
    }
}
