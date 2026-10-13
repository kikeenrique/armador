//
//  SimEraseCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-erase <platform>` — factory-reset the platform's canonical simulator (the pinned
//  SIM_DEVICE_* / SIM_OS_VERSION device, same resolution as `armador run`). Exists for the RealityKit
//  UI-test pass: accumulated sim state after several local suites degrades orbit-drag input to
//  near-dead (deterministic 0.0% pixel-delta with rotation demonstrably healthy in isolation — see
//  reference/gotchas.md § dirty sim), so `mise/tasks/test-uitests` erases before the serial 3D pass.
//  Clones inherit the source device's state, which is why erasing the source device is what matters.
//  A shutdown failure is tolerated (the device is usually already shut down); an erase failure throws.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimEraseCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-erase",
        abstract: "Factory-reset the platform's canonical simulator (pinned-runtime UDID), CI-equivalent clean state."
    )

    @Argument(help: "Platform whose canonical simulator to erase: ios | visionos.")
    var platform: Platform

    func run() async throws {
        // Same reason as `sim-ensure`: the device belongs to an Xcode's CoreSimulator world, so the
        // erase has to be issued by the Xcode the suite will run on.
        let (_, environment) = try ToolchainEnvironment.resolve()
        let target = try SimulatorList.target(for: platform, environment: environment)
        guard let udid = try await SimulatorEnsure.udid(for: platform, environment: environment) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to erase")
        }
        _ = try? await Shell.run("xcrun", ["simctl", "shutdown", udid], echo: false)
        try await Shell.run("xcrun", ["simctl", "erase", udid], echo: false)
        ArmadorLog.output.info("✓ erased \(target.device) (\(target.heading) \(target.osVersion), \(udid))")
    }
}
