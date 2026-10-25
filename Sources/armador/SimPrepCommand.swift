//
//  SimPrepCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// `armador sim-prep` — boots the worktree's simulator with `simctl` alone and waits for the boot.
///
/// It opens no GUI and grants no permission: a grant made before the app is installed is not applied
/// on the current simulators (specs/build-and-commands.md § Simulator boot and preparation).
struct SimPrepCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-prep",
        abstract: "Boot the platform's canonical simulator headless (no GUI) and wait for the boot to finish."
    )

    @Argument(help: "Platform whose canonical simulator to prepare: ios | visionos.")
    var platform: Platform

    func run() async throws {
        // The pinned Xcode first: the `simctl` that boots the device and the runner that later attaches
        // to it must be one Xcode's.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let udid = try await AppRunFlow.bootSimulator(platform: platform,
                                                      environment: environment,
                                                      developerDirectory: developerDirectory)
        ArmadorLog.output.info("✓ sim ready: \(udid)")
    }
}
