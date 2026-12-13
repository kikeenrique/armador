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
/// the plan, the direct case needs the boot, and a booted source device can still be cloned.
public enum TestDeviceBootPolicy {
    /// Why the device is booted before the run — the tail of the `▶ device:` header line.
    public static let reason = "not an explicit clone run — xcodebuild leaves a device it did not boot running"

    /// Whether the run boots its destination device before xcodebuild starts.
    ///
    /// - Parameters:
    ///   - platform: the platform under test; macOS runs in-process and has no simulator.
    ///   - requestsClones: whether the invocation itself asks xcodebuild for parallel clones — false for
    ///     `--no-parallel`, for a worker cap that resolved to exactly one
    ///     (``WorkerCap/runsDirectOnDevice(workers:)``), and for a `-testPlan` run with no typed
    ///     parallelism, where the plan decides.
    /// - Returns: true for every simulator run that does not explicitly ask for clones.
    public static func preBoots(platform: Platform, requestsClones: Bool) -> Bool {
        platform != .macOS && !requestsClones
    }
}
