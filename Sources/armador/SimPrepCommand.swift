//
//  SimPrepCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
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

    @Argument(help: "Platform whose canonical simulator to prepare: ios | visionos | tvos.")
    var platform: Platform

    /// The iOS device to boot instead of the canonical iPhone, as `armador test --device` names it.
    @Option(name: .customLong("device"), help: "iOS device to boot: iphone (default) | ipad | duo-cover | duo-inner.")
    var device: TestDevice?

    /// A watch boots with its phone, which this command does not boot, so watchOS is refused; a TV boots
    /// alone, and like `sim-reset` it may be a platform of the tests scheme only.
    func validate() throws {
        if platform == .tvOS {
            try platform.requireTested()
        } else {
            try platform.requireRunAndCaptureSupport(by: "sim-prep")
            try platform.requireDeclared()
        }
        if let refusal = device?.refusal(platform: platform) {
            throw ValidationError(refusal)
        }
    }

    func run() async throws {
        // The pinned Xcode first: the `simctl` that boots the device and the runner that later attaches
        // to it must be one Xcode's.
        let (developerDirectory, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        let environment = try device?.applied(to: toolchainEnvironment) ?? toolchainEnvironment
        let udid = try await AppRunFlow.bootSimulator(platform: platform,
                                                      environment: environment,
                                                      developerDirectory: developerDirectory)
        ArmadorLog.output.info("✓ sim ready: \(udid)")
    }
}
