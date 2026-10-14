//
//  RunCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador run <platform> [scheme] [launch args…]` — build + install + launch with no stale installs
//  (ADR-0022, replacing run-visionos / example-3d's shell bodies). Simulators get boot-by-UDID +
//  install + launch, all through `simctl` and with NO simulator GUI opened (2026-09-19 — a human who
//  wants to watch opens Device Hub themselves: Xcode ▸ Open Developer Tool ▸ Device Hub); macOS just
//  opens the built .app — that `open` is the app itself, not a simulator host. Trailing arguments
//  pass straight to `simctl launch` (e.g. `-uitestItem <rc>` to deep-link a item — read via
//  UserDefaults).
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct RunCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run",
        abstract: "Build a scheme and launch it fresh (headless simulator by pinned-runtime UDID; macOS opens the .app)."
    )

    @Argument(help: "Platform to run on: ios | macos | visionos.")
    var platform: Platform

    @Argument(help: "Scheme to build + launch (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    @Option(name: .long, help: "Bundle id to launch (default: resolved from the scheme's mise [env] var).")
    var bundleId: String?

    /// How the build reaches xcodebuild (``XcodebuildRoute``) — `via-tuist` unless typed, as for
    /// `armador build`.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.buildHelp)
    var route: XcodebuildRoute = .buildDefault

    @Argument(parsing: .allUnrecognized, help: "Extra `simctl launch` arguments (e.g. -uitestItem <rc>).")
    var launchArguments: [String] = []

    func run() async throws {
        // One Xcode for the build, the boot and the install — the branch's pin, read before the first
        // child is spawned.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let flow = try await AppRunFlow.make(platform: platform,
                                             scheme: scheme,
                                             layout: ReleaseLayout.fromEnvironment(),
                                             environment: environment,
                                             developerDirectory: developerDirectory)

        ArmadorLog.output.info("▶ building \(scheme) for \(platform.rawValue)…")
        try await flow.build(route: route)
        let app = try await flow.appURL()

        if platform == .macOS {
            try await Shell.run("open", [app.path])
            ArmadorLog.output.info("✓ launched \(app.path)")
            return
        }

        let bundleID = try flow.bundleID(explicit: bundleId)
        let udid = try await flow.bootSimulator()
        ArmadorLog.output.info("▶ installing \(app.path) → \(udid)")
        try await flow.installAndLaunch(udid: udid, app: app, bundleID: bundleID, launchArguments: launchArguments)
        ArmadorLog.output.info("✓ launched \(bundleID) on \(platform.rawValue) (\(udid))")
    }
}
