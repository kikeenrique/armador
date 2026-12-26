//
//  AppRunFlow.swift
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

/// The build → resolve → boot → install → launch sequence behind `armador run` and `armador shot`.
///
/// One device and one container throughout: the simulator is addressed by UDID on the pinned runtime,
/// never `booted`, because a co-booted iPhone simulator would take a visionOS install; and the build
/// and the product lookup share ``buildInvocation``, because a `-project` settings query hashes to a
/// different DerivedData folder than the workspace build. Nothing opens a simulator GUI
/// (specs/build-and-commands.md § Simulator boot and preparation).
struct AppRunFlow {
    let platform: Platform
    let scheme: String
    let layout: ReleaseLayout
    let environment: [String: String]
    /// The pinned Xcode (``ToolchainEnvironment``); every child runs under it.
    let developerDirectory: DeveloperDirectory
    /// The `-destination` every step uses — UDID-based for a simulator, resolved once in
    /// ``make(platform:scheme:layout:environment:developerDirectory:)``.
    let destination: String
    /// The canonical simulator's UDID, nil for macOS. Already ensured to exist.
    let simulatorUDID: String?

    /// What this flow builds — scheme, destination and container — read by both ``build(route:)`` and
    /// ``appURL(bundleID:)`` so they address the same DerivedData folder.
    var buildInvocation: BuildInvocation {
        BuildInvocation(
            scheme: scheme,
            destination: destination,
            workspace: WorkspaceLocation.workspace(in: layout.root)
        )
    }

    /// Ensures the platform's simulator exists and returns a flow pinned to its UDID.
    static func make(platform: Platform,
                     scheme: String,
                     layout: ReleaseLayout,
                     environment: [String: String],
                     developerDirectory: DeveloperDirectory) async throws -> AppRunFlow {
        let resolved = try await SimulatorEnsure.destination(for: platform, environment: environment)
        return AppRunFlow(platform: platform,
                          scheme: scheme,
                          layout: layout,
                          environment: environment,
                          developerDirectory: developerDirectory,
                          destination: resolved.destination,
                          simulatorUDID: resolved.udid)
    }

    /// Boots the platform's simulator, creating it first if this worktree has none, and returns its
    /// UDID. Throws for macOS. Static so `armador sim-prep` can boot without a build flow.
    static func bootSimulator(platform: Platform,
                              environment: [String: String],
                              developerDirectory: DeveloperDirectory) async throws -> String {
        guard let udid = try await SimulatorEnsure.udid(for: platform, environment: environment) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to boot")
        }
        try await boot(platform: platform, environment: environment, udid: udid, developerDirectory: developerDirectory)
        announceBoot(platform: platform, environment: environment, udid: udid)
        return udid
    }

    /// Boots `udid` and waits, bounded (``SimulatorBoot``): a device that does not come up fails the
    /// run with its state instead of hanging it.
    private static func boot(platform: Platform,
                             environment: [String: String],
                             udid: String,
                             developerDirectory: DeveloperDirectory) async throws {
        let target = try SimulatorList.target(for: platform, environment: environment)
        try await SimulatorBoot.bootAndWait(udid: udid, target: target, developerDirectory: developerDirectory)
    }

    /// One line naming the booted device, so a headless log still says what started; the UDID alone if
    /// the target cannot be re-read.
    private static func announceBoot(platform: Platform, environment: [String: String], udid: String) {
        if let target = try? SimulatorList.target(for: platform, environment: environment) {
            ArmadorLog.output.info("✓ sim booted (headless): \(target.device) — \(target.heading) \(target.osVersion) (\(udid))")
        } else {
            ArmadorLog.output.info("✓ sim booted (headless): \(udid)")
        }
    }

    /// Builds through `route`, the same launch `armador build` composes. Both routes build into the
    /// workspace's one DerivedData folder, so ``appURL(bundleID:)`` finds the product either way.
    func build(route: XcodebuildRoute) async throws {
        try await route.buildLaunch(for: buildInvocation).run()
    }

    /// The freshly built `.app`, from the container ``build(route:)`` used: that of the app `bundleID`
    /// names, else the scheme's (`AppLocator.appTarget(ofScheme:platform:bundleIdentifier:in:)`). Throws
    /// if missing.
    func appURL(bundleID: String? = nil) async throws -> URL {
        let target = try AppLocator.appTarget(ofScheme: scheme,
                                              platform: platform,
                                              bundleIdentifier: bundleID,
                                              in: FactsAccess.facts())
        let settings = try await AppLocator.buildSettings(for: buildInvocation, developerDirectory: developerDirectory)
        let path = try AppLocator.builtAppPath(fromBuildSettings: settings, scheme: scheme, target: target)
        let app = URL(fileURLWithPath: path)
        guard FileManager.default.fileExists(atPath: app.path) else {
            throw ValidationError("built app not found at \(app.path) (scheme=\(scheme))")
        }
        return app
    }

    /// Boots the simulator this flow is pinned to and returns its UDID.
    func bootSimulator() async throws -> String {
        guard let simulatorUDID else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to boot")
        }
        try await Self.boot(platform: platform,
                            environment: environment,
                            udid: simulatorUDID,
                            developerDirectory: developerDirectory)
        Self.announceBoot(platform: platform, environment: environment, udid: simulatorUDID)
        return simulatorUDID
    }

    /// Installs the app on `udid`, terminates any running instance, and launches with `launchArguments`.
    func installAndLaunch(udid: String, app: URL, bundleID: String, launchArguments: [String]) async throws {
        let toolchain = developerDirectory.environmentOverride
        try await Shell.run("xcrun", ["simctl", "install", udid, app.path], environment: toolchain)
        _ = try? await Shell.run("xcrun",
                                 ["simctl", "terminate", udid, bundleID],
                                 environment: toolchain,
                                 echo: false)
        try await Shell.run("xcrun",
                            ["simctl", "launch", udid, bundleID] + launchArguments,
                            environment: toolchain)
    }

    /// The launch bundle id: explicit wins, else that of the one app the scheme builds for the platform
    /// (the gathered facts).
    func bundleID(explicit: String?) throws -> String {
        try AppLocator.bundleIdentifier(forScheme: scheme,
                                        platform: platform,
                                        explicit: explicit,
                                        in: FactsAccess.facts())
    }
}
