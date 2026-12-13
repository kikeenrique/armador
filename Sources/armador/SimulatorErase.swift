//
//  SimulatorErase.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// The one way armador factory-resets a worktree simulator: `armador sim-erase`, the full reset of
/// `armador sim-reset`, and each erasing part of `armador test-parts` before it boots
/// (reference/gotchas.md § A "dirty" local sim degrades RealityKit orbit input to near-dead).
///
/// A failed shutdown is tolerated, since the device is usually shut down already; a failed erase
/// throws.
enum SimulatorErase {
    /// Shuts down and erases the simulator `environment` names for `platform`, creating it first if
    /// it does not exist, and prints the `✓ erased` line.
    ///
    /// - Parameters:
    ///   - platform: The simulator's platform.
    ///   - environment: The toolchain environment, already pointed at the device (`--device`).
    /// - Returns: The erased device's UDID.
    @discardableResult
    static func erase(platform: Platform, environment: [String: String]) async throws -> String {
        let target = try SimulatorList.target(for: platform, environment: environment)
        guard let udid = try await SimulatorEnsure.udid(for: platform, environment: environment) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to erase")
        }
        _ = try? await Shell.run("xcrun", ["simctl", "shutdown", udid], echo: false)
        try await Shell.run("xcrun", ["simctl", "erase", udid], echo: false)
        ArmadorLog.output.info("✓ erased \(target.device) (\(target.heading) \(target.osVersion), \(udid))")
        return udid
    }
}
