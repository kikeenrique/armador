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

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct AppRunFlow {
    let platform: Platform
    let scheme: String
    let layout: ReleaseLayout
    let environment: [String: String]

    /// Boot the platform's canonical simulator on the pinned runtime and open Simulator.app; returns
    /// the UDID. Throws for macOS (no simulator) or if the device/runtime pair doesn't exist. Static
    /// so scheme-less callers (`armador sim-prep`) can boot without a build flow.
    static func bootSimulator(platform: Platform, environment: [String: String]) throws -> String {
        guard let variable = SimulatorList.deviceEnvironmentVariable(for: platform),
              let heading = SimulatorList.listHeading(for: platform) else {
            throw ValidationError("\(platform.rawValue) has no simulator — nothing to boot")
        }
        guard let device = environment[variable], !device.isEmpty else {
            throw BuildDestinationError.missing(variable: variable)
        }
        guard let osVersion = environment["SIM_OS_VERSION"], !osVersion.isEmpty else {
            throw BuildDestinationError.missing(variable: "SIM_OS_VERSION")
        }
        let list = try Shell.run("xcrun", ["simctl", "list", "devices", "available"], echo: false)
        guard let udid = SimulatorList.udid(ofDevice: device, heading: heading, osVersion: osVersion, inListOutput: list) else {
            throw ValidationError("no '\(device)' simulator on \(heading) \(osVersion)")
        }
        _ = try? Shell.run("xcrun", ["simctl", "boot", udid], echo: false)
        try Shell.run("open", ["-a", "Simulator"], echo: false)
        return udid
    }

    /// Build the scheme for the platform's canonical destination (skippable for a relaunch-only pass).
    func build() throws {
        let invocation = try BuildInvocation(
            scheme: scheme,
            destination: BuildDestination.resolve(platform, environment: environment),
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
                                         destination: BuildDestination.resolve(platform, environment: environment)
                                     ),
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

    /// Instance form of ``bootSimulator(platform:environment:)`` for the run/shot flows.
    func bootSimulator() throws -> String {
        try AppRunFlow.bootSimulator(platform: platform, environment: environment)
    }

    /// Install the app on `udid`, terminate any running instance, and launch with `launchArguments`.
    func installAndLaunch(udid: String, app: URL, bundleID: String, launchArguments: [String]) throws {
        try Shell.run("xcrun", ["simctl", "install", udid, app.path])
        _ = try? Shell.run("xcrun", ["simctl", "terminate", udid, bundleID], echo: false)
        try Shell.run("xcrun", ["simctl", "launch", udid, bundleID] + launchArguments)
    }

    /// The launch bundle id: explicit wins, else the scheme's mise `[env]` variable.
    func bundleID(explicit: String?) throws -> String {
        try AppLocator.bundleIdentifier(forScheme: scheme, explicit: explicit, environment: environment)
    }
}
