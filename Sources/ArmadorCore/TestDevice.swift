//
//  TestDevice.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The iOS device an `armador test` run lands on, typed as `--device`: the canonical iPhone, the iPad, or
/// one of the iPhone Duo's two displays.
///
/// It is a destination, like the platform argument, not a tuning option: it moves no bound. Each value
/// reuses a showcase display (``ShowcaseDisplay``) for the two things a device needs — the mise `[env]`
/// variable naming its model, and the Duo display its UI tests make active — so the device matrix has
/// one source.
public enum TestDevice: String, CaseIterable, Sendable {
    case iPhone = "iphone"
    case iPad = "ipad"
    case duoCover = "duo-cover"
    case duoInner = "duo-inner"

    /// The showcase display whose model variable and Duo display this device uses.
    public var display: ShowcaseDisplay {
        switch self {
        case .iPhone:
            .iPhone
        case .iPad:
            .iPad
        case .duoCover:
            .duoCover
        case .duoInner:
            .duoInner
        }
    }

    /// The iPhone Duo display the run asks its UI tests to make active (`cover` or `inner`), handed to
    /// the test process as ``TestProcessVariables/duoDisplayVariable``; nil for a device without a hinge.
    /// The tests set the hinge themselves with `XCUIDevice.hinge`; armador never folds the device.
    public var duoDisplay: String? {
        display.duoDisplay
    }

    /// The suffix the run's label takes, so a device's result bundle, log and summary never overwrite
    /// the canonical iPhone's; nil for the iPhone, whose files keep the lane's own names.
    public var labelSuffix: String? {
        switch self {
        case .iPhone:
            nil
        case .iPad:
            "iPad"
        case .duoCover:
            "DuoCover"
        case .duoInner:
            "DuoInner"
        }
    }

    /// The label the run writes its files under: `base` with ``labelSuffix`` joined by a hyphen
    /// (`UITests-iOS-iPad`), the suffix alone for an empty base, and `base` unchanged for the iPhone.
    ///
    /// - Parameter base: The `--label` the caller typed.
    /// - Returns: The run's label.
    public func label(base: String) -> String {
        guard let labelSuffix else {
            return base
        }
        return base.isEmpty ? labelSuffix : "\(base)-\(labelSuffix)"
    }

    /// Why `--device` cannot be typed on a run on `platform`, or nil when it can: every value names an
    /// iOS simulator, so it is refused on macOS and visionOS — the canonical iPhone included, since
    /// typing it there is a mistake rather than a no-op.
    ///
    /// - Parameter platform: The run's platform.
    /// - Returns: The refusal message, or nil.
    public func refusal(platform: Platform) -> String? {
        guard platform == .iOS else {
            return "--device \(rawValue) names an iOS simulator; a \(platform.rawValue) run has no device to choose"
        }
        return nil
    }

    /// The environment overrides that point the run's iOS simulator at this device for one run: empty
    /// for the iPhone, the canonical device; otherwise the model from the device's `[env]` variable and
    /// this worktree's name for it (``ShowcaseSimulatorEnvironment``).
    ///
    /// - Parameter environment: The process environment (mise.toml `[env]`).
    /// - Throws: ``BuildDestinationError/missing(variable:)`` outside `mise run`.
    /// - Returns: The overrides to merge over `environment`.
    public func environmentOverrides(environment: [String: String]) throws -> [String: String] {
        try ShowcaseSimulatorEnvironment.overrides(forDisplay: display, environment: environment)
    }

    /// `environment` with ``environmentOverrides(environment:)`` merged over it — the environment an
    /// arm resolves its simulator from. Nothing is exported: the result is passed to the arm, never set
    /// on the process.
    ///
    /// - Parameter environment: The process environment (mise.toml `[env]`).
    /// - Throws: ``BuildDestinationError/missing(variable:)`` outside `mise run`.
    /// - Returns: The environment that names this device.
    public func applied(to environment: [String: String]) throws -> [String: String] {
        try environment.merging(environmentOverrides(environment: environment)) { _, override in override }
    }
}
