//
//  SimEnsureCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-ensure <platform>` — create this worktree's canonical simulator if it isn't there
//  yet, and print what it resolved to (TASK-0025). The build/test/run/erase arms already call
//  ``SimulatorEnsure`` themselves, so this exists for the human case: seeing WHICH device a fresh
//  worktree will use before a long suite, and provisioning it up front.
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

    @Argument(help: "Platform whose canonical simulator to ensure: ios | visionos (macos is a no-op).")
    var platform: Platform

    func run() async throws {
        // Devices and runtimes are per-Xcode, so the `simctl` that lists and creates them must be
        // the pinned Xcode's — otherwise a fresh worktree provisions its device under one Xcode and
        // the suite then looks for it under another.
        let (_, environment) = try ToolchainEnvironment.resolve()
        let udid = try await SimulatorEnsure.udid(for: platform,
                                                  environment: environment,
                                                  announceNoOp: true)
        if udid == nil {
            ArmadorLog.output.info("✓ \(platform.rawValue) has no simulator — nothing to ensure")
        }
    }
}
