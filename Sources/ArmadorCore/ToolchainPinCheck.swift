//
//  ToolchainPinCheck.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The tripwire for an UNCOORDINATED version bump (2026-09-19). The branch pins the toolchain in one
//  place — `mise.toml` `[env]`: `XCODE_VERSION`, `SIM_OS_VERSION` — and everything derives from it.
//  Three things can still drift out from under that pin, and each is silent until a lane reds for a
//  reason that looks like something else:
//
//  * The Xcode that ANSWERS is not the one pinned. `DEVELOPER_DIR` is derived by the locator, so this
//    would mean a stale exported value or a bundle whose Info.plist and `xcodebuild` disagree —
//    rare, and exactly the kind of thing worth failing on rather than discovering from drifted refs.
//  * The pinned SIMULATOR RUNTIME is not installed for that Xcode. `SimulatorEnsure` would fail
//    later, mid-lane, having already paid for a build.
//  * `codemagic.yaml`'s `xcode:` key has drifted from `XCODE_VERSION`. That key is the hosted image's
//    own selector and cannot be derived from mise, so it is a necessary DUPLICATE of the pin — and a
//    duplicate nothing checks is a duplicate that diverges. Codemagic passes its selected version in,
//    so this check is what makes the two agree or the lane red.
//
//  Run from `armador machine`, which both CI services execute FIRST in every lane and which a
//  developer runs by hand — so the whole graph is verified before a single build starts.
//
//  Pure: the pins, the strings the tools actually printed, and the expected simulator headings all
//  come in; the failures come out, in a fixed order, as sentences a CI log can be read from.
//

import Foundation

/// Checks the pinned toolchain against what the host actually answers.
public enum ToolchainPinCheck {
    /// The branch's two toolchain pins, as one value — `mise.toml` `[env]` sets them together and a
    /// bump edits them together, so they travel together.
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
    /// The second line is `Build version …`, which is not a version anyone pins, so only the first
    /// `Xcode <v>` line is read. Returns `nil` when the output has no such line at all — which is
    /// itself a drift worth reporting, not a reason to pass.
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
