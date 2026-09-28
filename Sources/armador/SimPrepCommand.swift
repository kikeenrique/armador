//
//  SimPrepCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-prep <platform> [--grant-location <bundle-id>…]` — make the canonical simulator
//  test-ready: boot it on the pinned runtime, wait for the boot to finish, and pre-grant privacy
//  permissions. `simctl` only — NO simulator GUI is opened (owner's decision 2026-09-19: every
//  `xcodebuild`/`simctl` command boots the device it needs by itself, and the "the visionOS runner
//  only bootstraps against a rendered display" claim was never measured — TC-96). A human who wants
//  to watch opens Device Hub themselves (Xcode ▸ Open Developer Tool ▸ Device Hub). The grant is what keeps UI-test runs
//  deterministic on a fresh device: `sim-erase`/recreation resets the TCC database, so the app's
//  CoreLocation prompt would otherwise float permanently over the spatial scene (no test answers it —
//  no flow needs location, and it outlives the app between launches).
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimPrepCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-prep",
        abstract: "Boot the platform's canonical simulator headless (no GUI, boot awaited) and pre-grant privacy permissions."
    )

    @Argument(help: "Platform whose canonical simulator to prepare: ios | visionos.")
    var platform: Platform

    @Option(name: .customLong("grant-location"),
            help: "Bundle id to pre-grant `location` to (repeatable).")
    var grantLocation: [String] = []

    func run() throws {
        // The Xcode first, before anything spawns: the `simctl` that boots the device and the runner
        // that later attaches to it must both be one Xcode's.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let udid = try AppRunFlow.bootSimulator(platform: platform,
                                                environment: environment,
                                                developerDirectory: developerDirectory)
        // `bootSimulator` has already waited for the boot to finish (bounded — `SimulatorBoot`,
        // TC-114): a TCC grant against a mid-boot device can be lost. The grant takes a second on a
        // booted device; it carries the same bound only so no step of sim-prep can wait forever.
        for bundleID in grantLocation {
            try Shell.run("xcrun",
                          ["simctl", "privacy", udid, "grant", "location", bundleID],
                          environment: developerDirectory.environmentOverride,
                          timeout: SimulatorBootPlan.bootWaitLimit)
        }
        ArmadorLog.output.info(
            "✓ sim ready: \(udid)\(grantLocation.isEmpty ? "" : " (location granted: \(grantLocation.joined(separator: ", ")))")"
        )
    }
}
