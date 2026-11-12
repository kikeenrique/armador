//
//  SimEraseCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador sim-erase` — factory-resets the worktree's simulator, which `test-uitests` runs first:
/// accumulated state degrades RealityKit orbit input, and clones inherit the source device's state
/// (reference/gotchas.md § A "dirty" local sim degrades RealityKit orbit input to near-dead).
///
/// A failed shutdown is tolerated, since the device is usually shut down already; a failed erase
/// throws.
struct SimEraseCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-erase",
        abstract: "Factory-reset the platform's canonical simulator (pinned-runtime UDID), CI-equivalent clean state."
    )

    @Argument(help: "Platform whose canonical simulator to erase: ios | visionos.")
    var platform: Platform

    /// The iOS device to erase instead of the canonical iPhone, as `armador test --device` names it.
    @Option(name: .customLong("device"), help: "iOS device to erase: iphone (default) | ipad | duo-cover | duo-inner.")
    var device: TestDevice?

    func validate() throws {
        if let refusal = device?.refusal(platform: platform) {
            throw ValidationError(refusal)
        }
    }

    func run() async throws {
        // The device belongs to an Xcode's CoreSimulator world, so the erase is issued by the pinned one.
        let (_, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        let environment = try device?.applied(to: toolchainEnvironment) ?? toolchainEnvironment
        let target = try SimulatorList.target(for: platform, environment: environment)
        guard let udid = try await SimulatorEnsure.udid(for: platform, environment: environment) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to erase")
        }
        _ = try? await Shell.run("xcrun", ["simctl", "shutdown", udid], echo: false)
        try await Shell.run("xcrun", ["simctl", "erase", udid], echo: false)
        ArmadorLog.output.info("✓ erased \(target.device) (\(target.heading) \(target.osVersion), \(udid))")
    }
}
