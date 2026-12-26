//
//  RunCommand.swift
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

/// `armador run` — builds, installs and launches the binary just built, never a stale install.
///
/// A simulator is booted, installed to and launched on by UDID through `simctl`, with no GUI; macOS
/// opens the built `.app` itself (specs/build-and-commands.md § Run, screenshot, inspect).
struct RunCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "run",
        abstract: "Build a scheme and launch it fresh (headless simulator by pinned-runtime UDID; macOS opens the .app)."
    )

    @Argument(help: "Platform to run on: ios | macos | visionos | tvos.")
    var platform: Platform

    @Argument(help: "Scheme to build + launch (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    @Option(name: .long, help: "Bundle id to launch (default: the scheme's app's for the platform, from build/armador.json).")
    var bundleId: String?

    /// How the build reaches xcodebuild (`XcodebuildRoute`) — `via-tuist` unless typed.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.buildHelp)
    var route: XcodebuildRoute = .buildDefault

    @Argument(parsing: .allUnrecognized, help: "Extra `simctl launch` arguments (e.g. -uitestItem <rc>).")
    var launchArguments: [String] = []

    func validate() throws {
        try platform.requireRunSupport(by: .run)
        try platform.requireDeclared(scheme: scheme)
    }

    func run() async throws {
        // One Xcode, the pinned one, for the build, the boot and the install.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let flow = try await AppRunFlow.make(platform: platform,
                                             scheme: scheme,
                                             layout: ReleaseLayout.fromEnvironment(),
                                             environment: environment,
                                             developerDirectory: developerDirectory)

        if platform == .macOS {
            // `open` takes the app itself, so a Mac scheme needs no bundle id.
            ArmadorLog.output.info("▶ building \(scheme) for \(platform.rawValue)…")
            try await flow.build(route: route)
            let app = try await flow.appURL(bundleID: bundleId)
            try await Shell.run("open", [app.path])
            ArmadorLog.output.info("✓ launched \(app.path)")
            return
        }

        // Before the build, so a scheme with no app to launch, or several, stops at once.
        let bundleID = try flow.bundleID(explicit: bundleId)
        ArmadorLog.output.info("▶ building \(scheme) for \(platform.rawValue)…")
        try await flow.build(route: route)
        let app = try await flow.appURL(bundleID: bundleID)
        let udid = try await flow.bootSimulator()
        ArmadorLog.output.info("▶ installing \(app.path) → \(udid)")
        try await flow.installAndLaunch(udid: udid, app: app, bundleID: bundleID, launchArguments: launchArguments)
        ArmadorLog.output.info("✓ launched \(bundleID) on \(platform.rawValue) (\(udid))")
    }
}
