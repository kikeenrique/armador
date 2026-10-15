//
//  AppRunFlow.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The shared build→resolve→boot→install→launch sequence behind `armador run` / `armador shot`
//  (ADR-0022, replacing xc_build/xc_app_path/xc_boot_sim/xc_install_launch in xcode-common.sh).
//  Builds with the same `--xcodebuild` launch as `armador build` (`tuist xcodebuild | xcsift` by default),
//  resolves the EXACT product from the
//  container that build used, and targets the simulator by UDID on the pinned runtime, never `booted`
//  (a co-booted iPhone sim would otherwise capture a visionOS install and fail "not made for this
//  device").
//
//  One ``BuildInvocation`` — ``buildInvocation`` — drives BOTH the build and the
//  `-showBuildSettings` read, so the two cannot name different containers. `BuildInvocation` pins
//  `-workspace` on every platform, so the settings query names the workspace too; a `-project` query
//  hashes to a different `DerivedData/ExampleApp-<hash>` directory and, on a Mac holding several
//  worktree containers, lands in a stale one and fails "built app not found" (P83, 2026-09-07). The
//  same-container principle itself is older (root-caused 2026-06-29, when the build named no
//  container and so built the generated project); only which container is the same one changed.
//
//  Since TC-70 the same UDID also IS the `-destination`, resolved once in ``make`` — so the build,
//  the `-showBuildSettings` read, the install and the launch all address one device by identity, and
//  a second device sharing its name cannot make xcodebuild ambiguous.
//
//  The flow opens NO simulator GUI (owner's decision, 2026-09-19): every `xcodebuild`/`simctl` command
//  boots the device it needs by itself, so `simctl boot` is the whole of it and the lanes run headless.
//  The boot and the wait for it go through `SimulatorBoot` (TC-114): bounded, and fatal on any
//  failure but "already booted".
//  A human who wants to watch opens Device Hub (Xcode ▸ Open Developer Tool ▸ Device Hub) themselves;
//  `armador shot` reads the framebuffer through `simctl io`, which needs no window at all.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct AppRunFlow {
    let platform: Platform
    let scheme: String
    let layout: ReleaseLayout
    let environment: [String: String]
    /// The Xcode this whole flow runs under — the branch's `mise.toml` pin, read by
    /// ``ToolchainEnvironment``. Every child inherits `DEVELOPER_DIR` for it, so the `simctl` that
    /// boots the device and the `xcodebuild` that built the product are one Xcode's.
    let developerDirectory: DeveloperDirectory
    /// The `-destination` every step of the flow uses — UDID-based for a simulator (TC-70), resolved
    /// ONCE in ``make(platform:scheme:layout:environment:)`` so the build, the `-showBuildSettings`
    /// read and the install all target the same device by identity.
    let destination: String
    /// The canonical simulator's UDID, nil for macOS. Already ensured to exist.
    let simulatorUDID: String?

    /// The single description of what this flow builds — scheme, destination and container. Both
    /// ``build()`` and ``appURL()`` read it, so the build and the product lookup always address the
    /// same DerivedData container (see header).
    var buildInvocation: BuildInvocation {
        BuildInvocation(
            scheme: scheme,
            destination: destination,
            workspace: layout.root.appendingPathComponent(ReleaseConfig.workspaceName)
        )
    }

    /// Ensure the platform's canonical simulator exists, resolve the destination from its UDID, and
    /// return a flow pinned to both. Announces the destination once (see `SimulatorEnsure`).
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

    /// Boot the platform's canonical simulator on the pinned runtime — headless, `simctl` only, no GUI
    /// — and return its UDID. Throws for macOS (no simulator). Static so scheme-less callers
    /// (`armador sim-prep`) can boot without a build flow. The device is CREATED if this worktree
    /// doesn't have it yet (TASK-0025 — `SimulatorEnsure`), so a fresh checkout boots without
    /// hand-provisioning.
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

    /// Boot `udid` and wait for the boot to finish, bounded — ``SimulatorBoot`` (TC-114): only the
    /// already-booted refusal is tolerated, and a device that does not come up fails the run with its
    /// state instead of hanging it.
    private static func boot(platform: Platform,
                             environment: [String: String],
                             udid: String,
                             developerDirectory: DeveloperDirectory) async throws {
        let target = try SimulatorList.target(for: platform, environment: environment)
        try await SimulatorBoot.bootAndWait(udid: udid, target: target, developerDirectory: developerDirectory)
    }

    /// One line naming the device this run booted — name, runtime and UDID — so a log still states what
    /// started even though nothing is on screen. Falls back to the UDID alone if the target can't be
    /// re-read (it was resolvable a moment ago, so this is belt and braces).
    private static func announceBoot(platform: Platform, environment: [String: String], udid: String) {
        if let target = try? SimulatorList.target(for: platform, environment: environment) {
            ArmadorLog.output.info("✓ sim booted (headless): \(target.device) — \(target.heading) \(target.osVersion) (\(udid))")
        } else {
            ArmadorLog.output.info("✓ sim booted (headless): \(udid)")
        }
    }

    /// Build the scheme for the platform's canonical destination (skippable for a relaunch-only pass),
    /// through `route` — the same launch `armador build` composes (``XcodebuildRoute/buildLaunch``).
    /// Both routes build the workspace into its one DerivedData folder, so ``appURL()`` finds the
    /// product either way.
    func build(route: XcodebuildRoute) async throws {
        try await route.buildLaunch(for: buildInvocation).run()
    }

    /// The freshly-built .app, resolved from the same container ``build()`` used (see header).
    /// Throws if missing.
    func appURL() async throws -> URL {
        let settings = try await Shell.run("xcodebuild",
                                           AppLocator.showBuildSettingsArguments(for: buildInvocation),
                                           environment: developerDirectory.environmentOverride,
                                           echo: false,
                                           stream: false)
        guard let dir = AppLocator.builtProductsDir(fromBuildSettings: settings) else {
            throw AppLocatorError.noBuiltProductsDir
        }
        let app = URL(fileURLWithPath: dir).appendingPathComponent("\(scheme).app")
        guard FileManager.default.fileExists(atPath: app.path) else {
            throw ValidationError("built app not found at \(app.path) (scheme=\(scheme))")
        }
        return app
    }

    /// Boot the simulator this flow is already pinned to (``make`` ensured it exists) — headless,
    /// `simctl` only, no GUI.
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

    /// Install the app on `udid`, terminate any running instance, and launch with `launchArguments`.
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

    /// The launch bundle id: explicit wins, else the scheme's mise `[env]` variable.
    func bundleID(explicit: String?) throws -> String {
        try AppLocator.bundleIdentifier(forScheme: scheme, explicit: explicit, environment: environment)
    }
}
