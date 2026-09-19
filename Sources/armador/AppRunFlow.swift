//
//  AppRunFlow.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The shared build→resolve→boot→install→launch sequence behind `armador run` / `armador shot`
//  (ADR-0022, replacing xc_build/xc_app_path/xc_boot_sim/xc_install_launch in xcode-common.sh).
//  Builds with the same tuist|xcsift contract as `armador build`, resolves the EXACT product from the
//  project container (never the workspace — stale-DerivedData gotcha), and targets the simulator by
//  UDID on the pinned runtime, never `booted` (a co-booted iPhone sim would otherwise capture a
//  visionOS install and fail "not made for this device").
//
//  Since TC-70 the same UDID also IS the `-destination`, resolved once in ``make`` — so the build,
//  the `-showBuildSettings` read, the install and the launch all address one device by identity, and
//  a second device sharing its name cannot make xcodebuild ambiguous.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct AppRunFlow {
    let platform: Platform
    let scheme: String
    let layout: ReleaseLayout
    let environment: [String: String]
    /// The Xcode this whole flow runs under — the branch's `mise.toml` pin, read by
    /// ``ToolchainEnvironment``. Every child inherits `DEVELOPER_DIR` for it; this is carried so the
    /// flow can resolve the simulator host GUI by path INSIDE that Xcode and name the pin.
    let developerDirectory: DeveloperDirectory
    /// The `-destination` every step of the flow uses — UDID-based for a simulator (TC-70), resolved
    /// ONCE in ``make(platform:scheme:layout:environment:)`` so the build, the `-showBuildSettings`
    /// read and the install all target the same device by identity.
    let destination: String
    /// The canonical simulator's UDID, nil for macOS. Already ensured to exist.
    let simulatorUDID: String?

    /// Ensure the platform's canonical simulator exists, resolve the destination from its UDID, and
    /// return a flow pinned to both. Announces the destination once (see `SimulatorEnsure`).
    static func make(platform: Platform,
                     scheme: String,
                     layout: ReleaseLayout,
                     environment: [String: String],
                     developerDirectory: DeveloperDirectory) throws -> AppRunFlow {
        let resolved = try SimulatorEnsure.destination(for: platform, environment: environment)
        return AppRunFlow(platform: platform,
                          scheme: scheme,
                          layout: layout,
                          environment: environment,
                          developerDirectory: developerDirectory,
                          destination: resolved.destination,
                          simulatorUDID: resolved.udid)
    }

    /// Boot the platform's canonical simulator on the pinned runtime and open the pinned Xcode's
    /// simulator host GUI; returns the UDID. Throws for macOS (no simulator). Static so scheme-less
    /// callers (`armador sim-prep`) can boot without a build flow. The device is CREATED if this
    /// worktree doesn't have it yet (TASK-0025 — `SimulatorEnsure`), so a fresh checkout boots without
    /// hand-provisioning.
    static func bootSimulator(platform: Platform,
                              environment: [String: String],
                              developerDirectory: DeveloperDirectory) throws -> String {
        guard let udid = try SimulatorEnsure.udid(for: platform, environment: environment) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to boot")
        }
        _ = try? Shell.run("xcrun",
                           ["simctl", "boot", udid],
                           environment: developerDirectory.environmentOverride,
                           echo: false)
        try openSimulatorHost(developerDirectory: developerDirectory)
        return udid
    }

    /// Open the GUI that hosts the simulators for the Xcode this run is PINNED to — `Simulator.app`
    /// up to Xcode 26, `Device Hub` from 27, resolved by path in ``SimulatorHostApp``. Never
    /// `open -a Simulator`: that is a name lookup, and Xcode 27 ships no app by that name (measured
    /// 2026-09-19, *"Unable to find application named 'Simulator'"*, which took the whole visionOS UI
    /// lane down).
    ///
    /// The directory arrives from the branch's `mise.toml` pin rather than from an `xcode-select -p`
    /// read here: on a host with two Xcodes the GUI has to belong to the same Xcode the `xcodebuild`
    /// and the `simctl` of this run belong to, and only one determined value gives that. Announces
    /// the app, its path AND the pin, so a CI log says which Xcode started it instead of leaving it
    /// to be inferred from the runner's global selection.
    static func openSimulatorHost(developerDirectory: DeveloperDirectory) throws {
        let host = try SimulatorHostApp.resolve(developerDirectory: developerDirectory.path)
        try Shell.run("open",
                      host.openArguments,
                      environment: developerDirectory.environmentOverride,
                      echo: false)
        print("""
        ✓ simulator host GUI: \(host.displayName) — \(host.applicationPath) \
        (\(developerDirectory.attribution))
        """)
    }

    /// Build the scheme for the platform's canonical destination (skippable for a relaunch-only pass).
    func build() throws {
        let invocation = BuildInvocation(
            scheme: scheme,
            destination: destination,
            workspace: layout.root.appendingPathComponent(ReleaseConfig.workspaceName)
        )
        try Shell.pipe("tuist",
                       invocation.tuistArguments,
                       into: "xcsift",
                       BuildInvocation.xcsiftArguments)
    }

    /// The freshly-built .app, resolved from the project container (see header). Throws if missing.
    func appURL() throws -> URL {
        let settings = try Shell.run("xcodebuild",
                                     AppLocator.showBuildSettingsArguments(
                                         project: ReleaseConfig.projectName,
                                         scheme: scheme,
                                         destination: destination
                                     ),
                                     environment: developerDirectory.environmentOverride,
                                     echo: false)
        guard let dir = AppLocator.builtProductsDir(fromBuildSettings: settings) else {
            throw AppLocatorError.noBuiltProductsDir
        }
        let app = URL(fileURLWithPath: dir).appendingPathComponent("\(scheme).app")
        guard FileManager.default.fileExists(atPath: app.path) else {
            throw ValidationError("built app not found at \(app.path) (scheme=\(scheme))")
        }
        return app
    }

    /// Boot the simulator this flow is already pinned to (``make`` ensured it exists).
    func bootSimulator() throws -> String {
        guard let simulatorUDID else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to boot")
        }
        _ = try? Shell.run("xcrun",
                           ["simctl", "boot", simulatorUDID],
                           environment: developerDirectory.environmentOverride,
                           echo: false)
        try Self.openSimulatorHost(developerDirectory: developerDirectory)
        return simulatorUDID
    }

    /// Install the app on `udid`, terminate any running instance, and launch with `launchArguments`.
    func installAndLaunch(udid: String, app: URL, bundleID: String, launchArguments: [String]) throws {
        let toolchain = developerDirectory.environmentOverride
        try Shell.run("xcrun", ["simctl", "install", udid, app.path], environment: toolchain)
        _ = try? Shell.run("xcrun",
                           ["simctl", "terminate", udid, bundleID],
                           environment: toolchain,
                           echo: false)
        try Shell.run("xcrun",
                      ["simctl", "launch", udid, bundleID] + launchArguments,
                      environment: toolchain)
    }

    /// The launch bundle id: explicit wins, else the scheme's mise `[env]` variable.
    func bundleID(explicit: String?) throws -> String {
        try AppLocator.bundleIdentifier(forScheme: scheme, explicit: explicit, environment: environment)
    }
}
