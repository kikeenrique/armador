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

        public init(subject: String, message: String) {
            self.subject = subject
            self.message = message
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

    /// The `simctl list runtimes` headings whose runtime at the pinned version the app's `platforms`
    /// need: one per simulator platform (`iOS`, `visionOS`); none for macOS, which runs on the host.
    public static func runtimeHeadings(for platforms: [Platform]) -> [String] {
        AppPlatforms.simulatorPlatforms(platforms).map { platform in
            switch platform {
            case .iOS:
                "iOS"
            case .visionOS:
                "visionOS"
            case .macOS:
                "macOS"
            }
        }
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
        return failures.map { "✗ \($0.subject): \($0.message)" }.joined(separator: "\n")
    }
}
