//
//  BuildCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador build <platform> [scheme]` — the build family's Swift home (ADR-0022), replacing the
//  build / build-macos / build-visionos shell tasks with one argument-style command (no privileged
//  platform, uniform default scheme). Simulator destinations are composed from the ensured device's
//  UDID (TC-70) and macOS reads DEST_MACOS from mise [env]; output goes through xcsift like every
//  build task before it.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct BuildCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "build",
        abstract: "Build a scheme for one platform's canonical destination (tuist xcodebuild | xcsift, or --xcodebuild direct)."
    )

    @Argument(help: "Platform to build for: ios | macos | visionos.")
    var platform: Platform

    @Argument(help: "Scheme to build (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    /// How the build reaches xcodebuild (``XcodebuildRoute``) — `via-tuist` unless typed
    /// (``XcodebuildRoute/buildDefault``).
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.buildHelp)
    var route: XcodebuildRoute = .buildDefault

    func run() async throws {
        let layout = ReleaseLayout.fromEnvironment()
        // `tuist xcodebuild` and the `simctl` behind the destination must be one Xcode's, which the
        // branch's pin already guarantees — this reads it and says which.
        let (_, environment) = try ToolchainEnvironment.resolve()
        // Create this worktree's own device if it isn't there yet (TASK-0025) and address it BY UDID
        // (TC-70) — a name-based -destination is ambiguous the moment two devices share the name.
        let destination = try await SimulatorEnsure.destination(for: platform, environment: environment).destination
        let invocation = BuildInvocation(
            scheme: scheme,
            destination: destination,
            workspace: layout.root.appendingPathComponent(ReleaseConfig.workspaceName)
        )

        try await route.buildLaunch(for: invocation, environment: ProcessInfo.processInfo.environment).run()
        ArmadorLog.output.info("✓ build OK: \(platform.rawValue) \(scheme)")
    }
}
