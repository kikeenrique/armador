//
//  ToolchainPinCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Checks the pinned toolchain against what the host actually answers.
///
/// Three drifts stay silent under the `mise.toml` pin until a lane goes red for a reason that looks
/// like something else: the Xcode that answers is not the pinned one, the pinned simulator runtime is
/// missing for it, and `codemagic.yaml`'s `xcode:` key — a selector mise cannot derive, so a necessary
/// duplicate of the pin — has moved apart from it. `armador machine` runs the check first in every
/// lane (`specs/testing-strategy.md` § Pin CI Xcode).
public enum ToolchainPinCheck {
    /// The branch's two toolchain pins, which a bump edits together.
    public struct Pins: Sendable, Equatable {
        /// `XCODE_VERSION`.
        public let xcodeVersion: String
        /// `SIM_OS_VERSION`.
        public let runtimeVersion: String

        public init(xcodeVersion: String, runtimeVersion: String) {
            self.xcodeVersion = xcodeVersion
            self.runtimeVersion = runtimeVersion
        }
    }

    /// One drift, phrased for a CI log.
    public struct Failure: Sendable, Equatable {
        /// What disagrees, e.g. `Xcode version`.
        public let subject: String
        /// The whole sentence, naming BOTH values.
        public let message: String

        /// The line a report prints for it.
        public var line: String {
            "✗ \(subject): \(message)"
        }

        public init(subject: String, message: String) {
            self.subject = subject
            self.message = message
        }
    }

    /// A simulator runtime pinned by a variable of its own, not `SIM_OS_VERSION`.
    public struct OwnRuntimePin: Sendable, Equatable {
        /// The `simctl list runtimes` heading, e.g. `watchOS`.
        public let heading: String
        /// The `[env]` variable, e.g. `SIM_OS_VERSION_WATCHOS`.
        public let variable: String

        public init(heading: String, variable: String) {
            self.heading = heading
            self.variable = variable
        }
    }

    /// The `Xcode 26.6` line `xcodebuild -version` opens with, reduced to `26.6`.
    ///
    /// Only the first `Xcode <v>` line is read; `Build version …` is not what anyone pins. Returns
    /// `nil` when there is no such line, which the check reports as a drift.
    public static func xcodeVersion(fromVersionOutput output: String) -> String? {
        for line in output.split(separator: "\n", omittingEmptySubsequences: true) {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            guard trimmed.hasPrefix("Xcode ") else {
                continue
            }
            let version = trimmed.dropFirst("Xcode ".count).trimmingCharacters(in: .whitespaces)
            return version.isEmpty ? nil : version
        }
        return nil
    }

    /// The `simctl list runtimes` headings whose runtime at the `SIM_OS_VERSION` pin the app's
    /// `platforms` need: one per simulator platform that shares that pin (`iOS`, `visionOS`); none for
    /// macOS, which runs on the host, nor for a platform with a pin of its own (``ownRuntimePins(for:)``).
    public static func runtimeHeadings(for platforms: [Platform]) -> [String] {
        AppPlatforms.simulatorPlatforms(platforms).compactMap { platform in
            guard SimulatorList.runtimeEnvironmentVariable(for: platform) == "SIM_OS_VERSION" else {
                return nil
            }
            return SimulatorList.listHeading(for: platform)
        }
    }

    /// The runtimes among `platforms` pinned by a variable of their own (watchOS, tvOS), each once.
    public static func ownRuntimePins(for platforms: [Platform]) -> [OwnRuntimePin] {
        AppPlatforms.simulatorPlatforms(platforms).compactMap { platform in
            guard let variable = SimulatorList.runtimeEnvironmentVariable(for: platform),
                  variable != "SIM_OS_VERSION",
                  let heading = SimulatorList.listHeading(for: platform) else {
                return nil
            }
            return OwnRuntimePin(heading: heading, variable: variable)
        }
    }

    /// The drift of one own-pinned runtime, nil when it agrees.
    ///
    /// - Parameters:
    ///   - pin: the runtime and its variable.
    ///   - version: the variable's value; nil or empty when `mise.toml` `[env]` does not set it, a stop
    ///     of its own, since the shared pin never stands in for it.
    ///   - installed: whether a runtime at `version` is installed under the pinned Xcode.
    ///   - xcodeVersion: the pinned Xcode, named in the message.
    public static func ownRuntimeFailure(pin: OwnRuntimePin,
                                         version: String?,
                                         installed: Bool,
                                         xcodeVersion: String) -> Failure? {
        guard let version, !version.isEmpty else {
            return Failure(
                subject: "\(pin.heading) runtime pin",
                message: """
                \(pin.variable) is not set, but the app tests on \(pin.heading). Set it in mise.toml [env] \
                to the \(pin.heading) runtime version to test on: \(pin.heading) versions are not iOS's, so \
                SIM_OS_VERSION does not stand in.
                """
            )
        }
        guard installed else {
            return Failure(
                subject: "\(pin.heading) simulator runtime",
                message: """
                \(pin.variable) pins \(version), but Xcode \(xcodeVersion) has no \(pin.heading) runtime \
                at that version installed. Install it in Xcode ▸ Settings ▸ Components, or move the pin.
                """
            )
        }
        return nil
    }

    /// Every drift between the pins and what the host answered — empty when the graph agrees.
    ///
    /// - Parameters:
    ///   - pins: `XCODE_VERSION` + `SIM_OS_VERSION` from `mise.toml` `[env]`.
    ///   - reportedXcodeVersion: what `xcodebuild -version` under `DEVELOPER_DIR` printed, already
    ///     reduced by ``xcodeVersion(fromVersionOutput:)``; `nil` when it printed no `Xcode` line.
    ///   - developerDirectory: the directory `xcodebuild` was run from, named in the message.
    ///   - missingRuntimeHeadings: the `simctl list runtimes` headings (`iOS`, `visionOS`) that have
    ///     NO runtime at the pinned version under this Xcode.
    ///   - serviceSelectedXcodeVersion: the version a CI service selected through its own key
    ///     (Codemagic's `environment.xcode:`), or `nil` where the service has no such key.
    public static func failures(pins: Pins,
                                reportedXcodeVersion: String?,
                                developerDirectory: String,
                                missingRuntimeHeadings: [String],
                                serviceSelectedXcodeVersion: String?) -> [Failure] {
        let pinnedXcodeVersion = pins.xcodeVersion
        let pinnedRuntimeVersion = pins.runtimeVersion
        var failures: [Failure] = []

        if reportedXcodeVersion != pinnedXcodeVersion {
            let reported = reportedXcodeVersion ?? "no `Xcode <version>` line"
            failures.append(Failure(
                subject: "Xcode version",
                message: """
                XCODE_VERSION pins \(pinnedXcodeVersion), but `xcodebuild -version` under \
                \(developerDirectory) reports \(reported). The pin and the toolchain that answers \
                must be the same Xcode.
                """
            ))
        }

        if !missingRuntimeHeadings.isEmpty {
            failures.append(Failure(
                subject: "simulator runtime",
                message: """
                SIM_OS_VERSION pins \(pinnedRuntimeVersion), but Xcode \(pinnedXcodeVersion) has no \
                \(missingRuntimeHeadings.joined(separator: " / ")) runtime at that version \
                installed. Install it in Xcode ▸ Settings ▸ Components, or move the pin.
                """
            ))
        }

        if let serviceSelectedXcodeVersion, serviceSelectedXcodeVersion != pinnedXcodeVersion {
            failures.append(Failure(
                subject: "CI service selector",
                message: """
                XCODE_VERSION pins \(pinnedXcodeVersion), but this service selected \
                \(serviceSelectedXcodeVersion) through its own key (codemagic.yaml `xcode:`). That \
                key is a necessary duplicate of the pin — bump both together.
                """
            ))
        }

        return failures
    }

    /// The whole verdict as one block: a `✓` line when the graph agrees, else every failure listed.
    public static func report(_ failures: [Failure], pins: Pins, developerDirectory: String) -> String {
        guard !failures.isEmpty else {
            return "✓ toolchain pin: Xcode \(pins.xcodeVersion) — \(developerDirectory)"
        }
        return failures.map(\.line).joined(separator: "\n")
    }
}
