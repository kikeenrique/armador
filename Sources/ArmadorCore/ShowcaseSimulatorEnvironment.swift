//
//  ShowcaseSimulatorEnvironment.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The environment overrides that point the iOS arms at a showcase display's device — for a showcase
/// canvas, and for `armador test --device` (``TestDevice``).
///
/// Every iOS arm resolves its simulator from `SIM_DEVICE_TYPE_IOS` and `SIM_DEVICE_IOS`
/// (``SimulatorList/target(for:environment:)``). A non-canonical display swaps both for one run: the
/// model comes from the display's own `[env]` variable, and the name follows mise.toml's per-worktree
/// rule, `<model> (<WORKTREE_TAG>)`, so the device is this worktree's own and is created on first use
/// like any other.
public enum ShowcaseSimulatorEnvironment {
    /// The overrides for `canvas`'s display (``overrides(forDisplay:environment:)``).
    ///
    /// - Throws: ``BuildDestinationError/missing(variable:)`` when the canvas's model variable or
    ///   `WORKTREE_TAG` is absent — the run is outside `mise run`.
    public static func overrides(for canvas: ShowcaseCanvas,
                                 environment: [String: String]) throws -> [String: String] {
        try overrides(forDisplay: canvas.display, environment: environment)
    }

    /// The overrides for `display`; empty for the canonical iPhone, Apple TV and Apple Vision Pro (each
    /// platform's device is already the one the environment names) and for the host Mac (no simulator).
    ///
    /// - Throws: ``BuildDestinationError/missing(variable:)`` when the display's model variable or
    ///   `WORKTREE_TAG` is absent — the run is outside `mise run`.
    public static func overrides(forDisplay display: ShowcaseDisplay,
                                 environment: [String: String]) throws -> [String: String] {
        // Only an iOS device other than the canonical iPhone stands in for it: the pair below is iOS's.
        guard display.platform == .iOS, display != .iPhone, let variable = display.deviceTypeVariable else {
            return [:]
        }
        let deviceType = try require(variable, in: environment)
        let tag = try require("WORKTREE_TAG", in: environment)
        return [
            "SIM_DEVICE_TYPE_IOS": deviceType,
            "SIM_DEVICE_IOS": "\(deviceType) (\(tag))"
        ]
    }

    private static func require(_ variable: String, in environment: [String: String]) throws -> String {
        guard let value = environment[variable], !value.isEmpty else {
            throw BuildDestinationError.missing(variable: variable)
        }
        return value
    }
}
