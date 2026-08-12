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
import ReleaseCore

struct SimEraseCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-erase",
        abstract: "Factory-reset the platform's canonical simulator (pinned-runtime UDID), CI-equivalent clean state."
    )

    @Argument(help: "Platform whose canonical simulator to erase: ios | visionos.")
    var platform: Platform

    func run() throws {
        let environment = ProcessInfo.processInfo.environment
        guard let variable = SimulatorList.deviceEnvironmentVariable(for: platform),
              let heading = SimulatorList.listHeading(for: platform) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to erase")
        }
        guard let device = environment[variable], !device.isEmpty else {
            throw BuildDestinationError.missing(variable: variable)
        }
        guard let osVersion = environment["SIM_OS_VERSION"], !osVersion.isEmpty else {
            throw BuildDestinationError.missing(variable: "SIM_OS_VERSION")
        }
        let list = try Shell.run("xcrun", ["simctl", "list", "devices", "available"], echo: false)
        guard let udid = SimulatorList.udid(ofDevice: device, heading: heading, osVersion: osVersion, inListOutput: list) else {
            throw ValidationError("no '\(device)' simulator on \(heading) \(osVersion)")
        }
        _ = try? Shell.run("xcrun", ["simctl", "shutdown", udid], echo: false)
        try Shell.run("xcrun", ["simctl", "erase", udid], echo: false)
        print("✓ erased \(device) (\(heading) \(osVersion), \(udid))")
    }
}
