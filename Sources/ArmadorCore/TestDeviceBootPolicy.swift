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
/// clones are xcodebuild's. A run whose plan decides parallelism is booted too: armador does not read
/// the plan, the direct case needs the boot, and a booted source device can still be cloned, though
/// xcodebuild may shut it down to clone it, so only a direct run's line promises it stays running.
public enum TestDeviceBootPolicy {
    /// A device a pre-booting run boots.
    public enum Device: Equatable, Sendable {
        /// The watch's companion phone (``WatchCompanion``).
        case companionPhone
        /// The run's own destination device.
        case destination
    }

    /// How a pre-booting run uses its device, which decides what its `▶ device:` line can promise.
    public enum DeviceUse: Equatable, Sendable {
        /// armador makes the run test on the device itself: `--no-parallel`, a worker cap of one, a watch.
        case direct
        /// A `-testPlan` run with no typed parallelism: a plan whose targets are parallelizable tests on
        /// clones, and xcodebuild may shut the original down to clone it.
        case planDecides
    }

    /// Why the device is booted before the run, and what the run does with it — the tail of the
    /// `▶ device:` header line.
    public static func reason(_ use: DeviceUse) -> String {
        switch use {
        case .direct:
            "a direct run — xcodebuild leaves a device it did not boot running"
        case .planDecides:
            "the test plan decides parallelism — a plan that tests in parallel runs on clones, and "
                + "xcodebuild may shut this device down to clone it"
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
    /// - Returns: true for every simulator run that does not explicitly ask for clones, and for every
    ///   watch run (``runsDirectOnly(_:)``).
    public static func preBoots(platform: Platform, requestsClones: Bool) -> Bool {
        platform != .macOS && (!requestsClones || runsDirectOnly(platform))
    }

    /// Whether the platform's runs always test directly on the destination device, never on parallel
    /// clones, as with `--no-parallel`: a clone of a watch simulator is not paired with a phone.
    public static func runsDirectOnly(_ platform: Platform) -> Bool {
        platform == .watchOS
    }

    /// The devices a pre-booting run boots, in order: a watch run boots its companion phone first, so
    /// the pair is up when the watch comes up; every other simulator run boots its destination alone.
    public static func bootOrder(platform: Platform) -> [Device] {
        platform == .watchOS ? [.companionPhone, .destination] : [.destination]
    }
}
