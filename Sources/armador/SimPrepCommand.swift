//
//  SimPrepCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-prep <platform> [--grant-location <bundle-id>…]` — make the canonical simulator
//  test-ready: boot it on the pinned runtime with the pinned Xcode's simulator host GUI open (the visionOS XCUITest
//  runner only bootstraps against a rendered display — gotchas § visionOS XCUITest), wait for the
//  boot to finish, and pre-grant privacy permissions. The grant is what keeps UI-test runs
//  deterministic on a fresh device: `sim-erase`/recreation resets the TCC database, so the app's
//  CoreLocation prompt would otherwise float permanently over the spatial scene (no test answers it —
//  no flow needs location, and it outlives the app between launches).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct SimPrepCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-prep",
        abstract: "Boot the platform's canonical simulator (GUI open, boot awaited) and pre-grant privacy permissions."
    )

    @Argument(help: "Platform whose canonical simulator to prepare: ios | visionos.")
    var platform: Platform

    @Option(name: .customLong("grant-location"),
            help: "Bundle id to pre-grant `location` to (repeatable).")
    var grantLocation: [String] = []

    func run() throws {
        // The Xcode first, before anything spawns: the GUI this boots, the `simctl` that boots the
        // device and the runner that later attaches to it must all be one Xcode's.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let udid = try AppRunFlow.bootSimulator(platform: platform,
                                                environment: environment,
                                                developerDirectory: developerDirectory)
        // Block until the boot actually finishes — a TCC grant against a mid-boot device can be lost.
        _ = try Shell.run("xcrun", ["simctl", "bootstatus", udid], echo: false)
        for bundleID in grantLocation {
            try Shell.run("xcrun", ["simctl", "privacy", udid, "grant", "location", bundleID])
        }
        print(
            "✓ sim ready: \(udid)\(grantLocation.isEmpty ? "" : " (location granted: \(grantLocation.joined(separator: ", ")))")"
        )
    }
}
