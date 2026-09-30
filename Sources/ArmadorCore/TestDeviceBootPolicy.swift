//
//  TestDeviceBootPolicy.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Whether `armador test` boots the destination simulator ITSELF before xcodebuild starts (owner go,
//  2026-09-30). xcodebuild shuts down, at the end of the run, a device it booted itself, and every such
//  shutdown kills a handful of simulator daemons past their SIGTERM deadline — measured on one 5-test
//  suite: a shut-down device gave 5 `SIGTERM_TIMEOUT` crash reports and was shut down afterwards; the
//  same device pre-booted gave 0 and stayed booted; the same suite from Xcode gave 0. A device
//  xcodebuild finds booted, it leaves running.
//
//  The rule is "every simulator run that does not EXPLICITLY ask for clones". A run that asks for them
//  (`-parallel-testing-enabled YES`, from armador's worker cap) tests on clones xcodebuild creates, boots
//  and shuts down itself, so booting the source device would change nothing about them. A run whose
//  `-testPlan` decides parallelism may run direct (a plan whose targets are not "Execute in parallel")
//  or on clones (one whose targets are), and armador does not read the plan to find out: it boots the
//  device either way, because the direct case needs it and a booted source device does not stop
//  xcodebuild cloning it (a parallel plan ran green on clones from a pre-booted device, 2026-09-30).
//  Native macOS has no simulator at all.
//

import Foundation
import ReleaseCore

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
