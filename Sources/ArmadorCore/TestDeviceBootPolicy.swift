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
//  Only a DIRECT simulator run is pre-booted: the one device the run addresses is the one it tests on.
//  A parallel run tests on clones xcodebuild creates, boots and shuts down itself, so booting the
//  source device would change nothing about them; native macOS has no simulator at all.
//

import Foundation
import ReleaseCore

public enum TestDeviceBootPolicy {
    /// Why the device is booted before the run — the tail of the `▶ device:` header line.
    public static let reason = "direct run — xcodebuild leaves a device it did not boot running"

    /// Whether the run boots its destination device before xcodebuild starts.
    ///
    /// - Parameters:
    ///   - platform: the platform under test; macOS runs in-process and has no simulator.
    ///   - parallel: whether the invocation runs on parallel clones — false for `--no-parallel` and for
    ///     a worker cap that resolved to exactly one (``WorkerCap/runsDirectOnDevice(workers:)``).
    /// - Returns: true only for a simulator platform run direct on its device.
    public static func preBoots(platform: Platform, parallel: Bool) -> Bool {
        platform != .macOS && !parallel
    }
}
