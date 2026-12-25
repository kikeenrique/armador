//
//  SimEnsureCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador sim-ensure` — creates this worktree's simulator if missing and prints what it resolved to.
//  Every arm already calls `SimulatorEnsure`; this is for a person who wants to see the device, or
//  provision it, before a long suite.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimEnsureCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-ensure",
        abstract: "Create this worktree's canonical simulator on the pinned runtime if missing (idempotent)."
    )

    @Argument(help: "Platform whose canonical simulator to ensure: ios | visionos | watchos | tvos (macos is a no-op).")
    var platform: Platform

    func validate() throws {
        try platform.requireTested()
    }

    func run() async throws {
        // Devices and runtimes are per Xcode, so the pinned one lists and creates them; otherwise the
        // device is provisioned under one Xcode and looked for under another.
        let (_, environment) = try ToolchainEnvironment.resolve()
        let udid = try await SimulatorEnsure.udid(for: platform,
                                                  environment: environment,
                                                  announceNoOp: true)
        if udid == nil {
            ArmadorLog.output.info("✓ \(platform.rawValue) has no simulator — nothing to ensure")
        }
    }
}
