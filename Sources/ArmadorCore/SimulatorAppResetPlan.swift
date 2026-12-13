//
//  SimulatorAppResetPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The in-place reset `armador sim-reset` runs by default and `armador test-parts` gives a run whose `erase`
/// is `true`: the scheme's apps cleaned off the booted device with no shutdown
/// (`specs/testing-strategy.md` § UI-test lane; `specs/build-and-commands.md` § Tests, *`test-parts`*).
///
/// The device stays booted, so the reset touches only what belongs to the app: each bundle identifier is
/// uninstalled (`simctl uninstall <device> <bundle id>`, which takes the app's data container with it) and
/// its privacy grants reset (`simctl privacy <device> reset all <bundle id>`), then the device's keychain
/// is reset (`simctl keychain <device> reset`). Other apps' data, system settings, the pasteboard and the
/// locale stay as they are; that is what the full reset (`sim-reset --full`, `erase: "device"`) is for.
public struct SimulatorAppResetPlan: Sendable, Equatable {
    /// One `xcrun simctl` invocation of the reset.
    public struct Step: Sendable, Equatable {
        public let executable: String
        public let arguments: [String]
        /// Whether a non-zero exit is ignored: an extension's identifier or an app not installed yet has
        /// nothing to uninstall or reset, which is the clean state the step asks for.
        public let tolerateFailure: Bool

        public init(executable: String, arguments: [String], tolerateFailure: Bool) {
            self.executable = executable
            self.arguments = arguments
            self.tolerateFailure = tolerateFailure
        }
    }

    /// The booted device's UDID.
    public let udid: String
    /// The scheme's app and extension bundle identifiers, app first.
    public let bundleIdentifiers: [String]

    /// The invocations in order: per bundle identifier its uninstall then its privacy reset, then the one
    /// keychain reset, the only step whose failure stops the run.
    public var steps: [Step] {
        var steps: [Step] = []
        for bundleIdentifier in bundleIdentifiers {
            steps.append(Step(executable: "xcrun",
                              arguments: ["simctl", "uninstall", udid, bundleIdentifier],
                              tolerateFailure: true))
            steps.append(Step(executable: "xcrun",
                              arguments: ["simctl", "privacy", udid, "reset", "all", bundleIdentifier],
                              tolerateFailure: true))
        }
        steps.append(Step(executable: "xcrun", arguments: ["simctl", "keychain", udid, "reset"], tolerateFailure: false))
        return steps
    }

    public init(udid: String, bundleIdentifiers: [String]) {
        self.udid = udid
        self.bundleIdentifiers = bundleIdentifiers
    }
}
