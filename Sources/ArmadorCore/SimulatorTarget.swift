//
//  SimulatorTarget.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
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
