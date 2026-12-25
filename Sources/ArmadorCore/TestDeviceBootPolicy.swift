//
//  TestDeviceBootPolicy.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Whether `armador test` boots the destination simulator itself before xcodebuild starts.
///
/// xcodebuild shuts down a device it booted, and that shutdown leaves simulator daemon crash reports
/// behind; a device it finds booted it leaves running (`reference/gotchas.md` § *Simulator daemon
/// crash reports (SIGTERM_TIMEOUT) pile up…*). An explicit clone run gains nothing from it, since the
/// clones are xcodebuild's. A run whose plan decides parallelism is decided from the plan the run
/// names: a plan with a parallelizable target tests on clones and is not booted, since xcodebuild may
/// shut the source down to clone it; a plan whose every target is explicitly serial is direct. When the
/// plan cannot be read, or leaves a target's setting to the editor default, the run is booted, because
/// the direct case needs the boot, and its line promises nothing about the device after the run.
public enum TestDeviceBootPolicy {
    /// A device a pre-booting run boots.
    public enum Device: Equatable, Sendable {
        /// The watch's companion phone (``WatchCompanion``).
        case companionPhone
        /// The run's own destination device.
        case destination
    }

    /// How a run uses its device, which decides whether it is booted first and what its `▶ device:`
    /// line can promise.
    public enum DeviceUse: Equatable, Sendable {
        /// The run tests on the device itself: `--no-parallel`, a worker cap of one, a watch or a TV, or
        /// a plan whose every target is explicitly serial.
        case direct
        /// A `-testPlan` run with no typed parallelism whose plan could not be read, or leaves a target's
        /// "Execute in parallel" to the editor default: it may test on clones, and xcodebuild may shut
        /// the original down to clone it.
        case planDecides
        /// A `-testPlan` run with no typed parallelism whose plan has a parallelizable target: it tests
        /// on clones, so the checkout's device is not booted first.
        case planOnClones
    }

    /// The `▶ device:` line of a run that tests on clones by its plan, printed in place of a boot.
    public static let notBootedLine = "▶ device: not booted by this run (\(reason(.planOnClones)))"

    /// How the run uses its device.
    ///
    /// - Parameters:
    ///   - platform: The platform under test; a watch or TV run is always direct (``runsDirectOnly(_:)``).
    ///   - planDecides: Whether a forwarded `-testPlan` decides parallelism, with none typed
    ///     (``TestTuningOptions/planDecidesParallelism(arguments:typed:)``).
    ///   - plan: The plan the run names, as read before the run; nil when it could not be located or
    ///     read, or was not read (`--without-building`).
    /// - Returns: ``DeviceUse/direct`` for a run that does not leave parallelism to the plan, else what
    ///   the plan says, or ``DeviceUse/planDecides`` when it says nothing certain.
    public static func use(platform: Platform, planDecides: Bool, plan: TestPlanFile?) -> DeviceUse {
        // Native macOS has no device to boot or clone, whatever its plan says.
        guard planDecides, platform != .macOS, !runsDirectOnly(platform) else {
            return .direct
        }
        guard let plan else {
            return .planDecides
        }
        if plan.entries.contains(where: { $0.parallelizable == true }) {
            return .planOnClones
        }
        return plan.entries.allSatisfy { $0.parallelizable == false } ? .direct : .planDecides
    }

    /// Why the device is booted before the run, or not, and what the run does with it — the tail of the
    /// `▶ device:` header line.
    public static func reason(_ use: DeviceUse) -> String {
        switch use {
        case .direct:
            "a direct run — xcodebuild leaves a device it did not boot running"
        case .planDecides:
            "the test plan decides parallelism — a plan that tests in parallel runs on clones, and "
                + "xcodebuild may shut this device down to clone it"
        case .planOnClones:
            "the test plan tests in parallel, on clones, so the checkout's device is not booted first"
        }
    }

    /// What the boot found, for the `▶ device:` and `▶ companion phone:` lines: `was already running`, or
    /// `booted by this run`, which a direct run follows with `, left running`. A run whose plan decides
    /// promises nothing about the device's state after it.
    public static func bootState(_ outcome: SimulatorBootOutcome, use: DeviceUse) -> String {
        switch outcome {
        case .alreadyBooted:
            "was already running"
        case .booted,
             .failed:
            use == .direct ? "booted by this run, left running" : "booted by this run"
        }
    }

    /// The whole `▶ device:` line.
    public static func deviceLine(_ outcome: SimulatorBootOutcome, use: DeviceUse) -> String {
        "▶ device: \(bootState(outcome, use: use)) (\(reason(use)))"
    }

    /// Whether the run boots its destination device before xcodebuild starts.
    ///
    /// - Parameters:
    ///   - platform: the platform under test; macOS runs in-process and has no simulator.
    ///   - requestsClones: whether the invocation itself asks xcodebuild for parallel clones — false for
    ///     `--no-parallel`, for a worker cap that resolved to exactly one
    ///     (``WorkerCap/runsDirectOnDevice(workers:)``), and for a `-testPlan` run with no typed
    ///     parallelism, where the plan decides.
    ///   - use: How the run uses its device (``use(platform:planDecides:plan:)``).
    /// - Returns: true for every simulator run that neither asks for clones nor names a plan that tests
    ///   on them, and for every watch or TV run (``runsDirectOnly(_:)``).
    public static func preBoots(platform: Platform, requestsClones: Bool, use: DeviceUse) -> Bool {
        platform != .macOS && (runsDirectOnly(platform) || (!requestsClones && use != .planOnClones))
    }

    /// Whether the platform's runs always test directly on the destination device, never on parallel
    /// clones, as with `--no-parallel`.
    public static func runsDirectOnly(_ platform: Platform) -> Bool {
        directOnlyReason(platform) != nil
    }

    /// Why ``runsDirectOnly(_:)`` holds, for the `▶ machine:` line; nil for a platform that may use clones.
    /// A clone of a watch simulator is not paired with a phone; a TV run uses the checkout's one device.
    public static func directOnlyReason(_ platform: Platform) -> String? {
        switch platform {
        case .watchOS:
            "watchOS, direct on the paired watch (a clone is not paired)"
        case .tvOS:
            "tvOS, direct on the checkout's device (armador uses no tvOS clones)"
        case .iOS,
             .macOS,
             .visionOS:
            nil
        }
    }

    /// The devices a pre-booting run boots, in order: a watch run boots its companion phone first, so
    /// the pair is up when the watch comes up; every other simulator run boots its destination alone.
    public static func bootOrder(platform: Platform) -> [Device] {
        platform == .watchOS ? [.companionPhone, .destination] : [.destination]
    }
}
