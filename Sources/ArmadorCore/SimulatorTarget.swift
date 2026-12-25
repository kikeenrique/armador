//
//  SimulatorTarget.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// A platform's canonical simulator, as configured in mise.toml `[env]`: the per-worktree device
/// NAME to target, the device TYPE (model) to create it from, and the pinned runtime it lives on.
public struct SimulatorTarget: Equatable, Sendable {
    /// `SIM_DEVICE_IOS` / `SIM_DEVICE_VISIONOS` / `SIM_DEVICE_WATCHOS` / `SIM_DEVICE_TVOS` — the
    /// worktree-suffixed name, e.g. `iPhone 18 Pro (<checkout dir>)`.
    public let device: String
    /// `SIM_DEVICE_TYPE_IOS` / `SIM_DEVICE_TYPE_VISIONOS` / `SIM_DEVICE_TYPE_WATCHOS` /
    /// `SIM_DEVICE_TYPE_TVOS` — the model, e.g. `iPhone 18 Pro`. What the snapshot corpus is pinned to,
    /// and what `simctl create` needs.
    public let deviceType: String
    /// The heading `simctl list` groups this platform under (`iOS` / `visionOS` / `watchOS` / `tvOS`).
    public let heading: String
    /// The pinned runtime version — never `latest`.
    public let osVersion: String
    /// The `[env]` variable ``osVersion`` came from (``SimulatorList/runtimeEnvironmentVariable(for:)``),
    /// named in a stop line about it.
    public let runtimeVariable: String

    public init(device: String,
                deviceType: String,
                heading: String,
                osVersion: String,
                runtimeVariable: String = "SIM_OS_VERSION") {
        self.device = device
        self.deviceType = deviceType
        self.heading = heading
        self.osVersion = osVersion
        self.runtimeVariable = runtimeVariable
    }
}
