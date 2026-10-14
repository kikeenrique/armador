//
//  ShotCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador shot <platform> [scheme] --output <png> [launch args…]` — launch fresh, settle, and
//  capture the simulator's composited scene via `simctl io <udid> screenshot` (ADR-0022, replacing
//  the vision-shots / vision-volume-shot shell bodies). On visionOS this captures the SPATIAL
//  composite (window placement/size) that XCUITest screenshots render blank — see
//  documentation/reference/gotchas.md § visionOS. `--no-build` reuses the last build+install for a
//  second capture of the same binary (e.g. detail screen then 3D volume).
//
//  No simulator GUI is opened (2026-09-19): `simctl io … screenshot` reads the device's framebuffer,
//  so the capture needs no window on screen. A human who wants to watch opens Device Hub themselves
//  (Xcode ▸ Open Developer Tool ▸ Device Hub).
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct ShotCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "shot",
        abstract: "Build, launch, settle, and screenshot the headless simulator's composited scene to a PNG (no GUI needed)."
    )

    @Argument(help: "Platform to shoot on: ios | visionos (macOS has no simulator).")
    var platform: Platform

    @Argument(help: "Scheme to build + launch (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    @Option(name: .long, help: "Screenshot output path (PNG).")
    var output: String

    @Option(name: .long, help: "Seconds to wait after launch before capturing (renders need to settle).")
    var settle: UInt32 = 12

    @Option(name: .long, help: "Bundle id to launch (default: resolved from the scheme's mise [env] var).")
    var bundleId: String?

    /// How the build reaches xcodebuild (``XcodebuildRoute``) — `via-tuist` unless typed, as for
    /// `armador build`.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.buildHelp)
    var route: XcodebuildRoute = .buildDefault

    @Flag(name: .long, help: "Skip the build (reuse the previous build+install for a second capture).")
    var noBuild = false

    @Flag(name: .long, help: "Terminate the app after capturing.")
    var terminate = false

    @Argument(parsing: .allUnrecognized, help: "Extra `simctl launch` arguments (e.g. -uitest3DItem <rc>).")
    var launchArguments: [String] = []

    func run() async throws {
        // One Xcode for the build, the boot, the install and the `simctl io` capture.
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        let flow = try await AppRunFlow.make(platform: platform,
                                             scheme: scheme,
                                             layout: ReleaseLayout.fromEnvironment(),
                                             environment: environment,
                                             developerDirectory: developerDirectory)
        let bundleID = try flow.bundleID(explicit: bundleId)

        if !noBuild {
            ArmadorLog.output.info("▶ building \(scheme) for \(platform.rawValue)…")
            try await flow.build(route: route)
        }
        let app = try await flow.appURL()
        let udid = try await flow.bootSimulator()

        ArmadorLog.output.info("▶ installing + launching on \(platform.rawValue) (\(udid))…")
        try await flow.installAndLaunch(udid: udid, app: app, bundleID: bundleID, launchArguments: launchArguments)

        ArmadorLog.output.info("▶ waiting \(settle)s for the scene to render…")
        try await Task.sleep(for: .seconds(settle))

        let outputURL = URL(fileURLWithPath: output)
        try FileManager.default.createDirectory(at: outputURL.deletingLastPathComponent(),
                                                withIntermediateDirectories: true)
        try await Shell.run("xcrun", ["simctl", "io", udid, "screenshot", outputURL.path], echo: false)
        if terminate {
            _ = try? await Shell.run("xcrun", ["simctl", "terminate", udid, bundleID], echo: false)
        }
        ArmadorLog.output.info("✓ captured \(output)")
    }
}
