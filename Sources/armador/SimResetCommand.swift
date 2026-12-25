//
//  SimResetCommand.swift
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

/// `armador sim-reset` — prepares the worktree's simulator for a UI-test run, before `sim-prep`: the
/// light reset in place by default, the full reset for visionOS (`SimulatorResetDecision`;
/// specs/testing-strategy.md § UI-test lane).
struct SimResetCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-reset",
        abstract: "Reset the platform's canonical simulator for a UI-test run: light in place, full for visionOS.",
        discussion: """
        light (the default but on visionOS): boots the device if it is off, never shuts it down, then \
        uninstalls every app, extension and UI-test runner the scheme installs on that device (on watchos \
        the watch app its iOS app embeds), resets their privacy grants and resets the keychain. \
        full (the default on visionOS): shutdown and factory erase, as sim-erase, then boot. --full and \
        --light force either on any platform. On watchos the paired phone also gets the light reset, \
        for the default scheme's iOS apps, extensions and UI-test runners.
        """
    )

    @Argument(help: "Platform whose canonical simulator to reset: ios | visionos | watchos (also its paired phone) | tvos.")
    var platform: Platform

    /// The iOS device to reset instead of the canonical iPhone, as `armador test --device` names it.
    @Option(name: .customLong("device"), help: "iOS device to reset: iphone (default) | ipad | duo-cover | duo-inner.")
    var device: TestDevice?

    @Option(name: .customLong("scheme"), help: "The scheme whose apps the light reset removes (default: the app's).")
    var scheme: String?

    @Flag(name: .customLong("full"), help: "Run the full reset (shutdown, factory erase, boot) whatever the platform.")
    var full: Bool = false

    @Flag(name: .customLong("light"), help: "Run the light reset (in place, no shutdown) whatever the platform.")
    var light: Bool = false

    func validate() throws {
        try platform.requireTested()
        if let refusal = device?.refusal(platform: platform) {
            throw ValidationError(refusal)
        }
        _ = try decision()
    }

    func run() async throws {
        let decision = try decision()
        // The light reset's bundle ids come from the facts, read before any device is touched so a
        // missing or unknown scheme stops the command first.
        let bundleIdentifiers = decision.kind == .light ? try schemeBundleIdentifiers() : []
        // The companion phone holds the watch app's iOS app: the default scheme's apps.
        let companionBundleIdentifiers = decision.resetsCompanion ? try defaultSchemeBundleIdentifiers() : []
        // The device belongs to an Xcode's CoreSimulator world, so every step is issued by the pinned one.
        let (developerDirectory, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        let environment = try device?.applied(to: toolchainEnvironment) ?? toolchainEnvironment
        ArmadorLog.output.info("\(decision.line)")
        if decision.resetsCompanion {
            try await resetCompanion(bundleIdentifiers: companionBundleIdentifiers,
                                     environment: environment,
                                     developerDirectory: developerDirectory)
        }
        if decision.kind == .full {
            try await SimulatorErase.erase(platform: platform, environment: environment)
        }
        let udid = try await AppRunFlow.bootSimulator(platform: platform,
                                                      environment: environment,
                                                      developerDirectory: developerDirectory)
        if decision.kind == .light {
            if bundleIdentifiers.isEmpty {
                ArmadorLog.diagnostics.warning("⚠︎ the scheme installs no app, so only the keychain is reset")
            }
            try await SimulatorAppReset.reset(udid: udid, bundleIdentifiers: bundleIdentifiers, environment: environment)
            let apps = bundleIdentifiers.isEmpty ? "" : " (\(bundleIdentifiers.joined(separator: ", ")))"
            ArmadorLog.output.info("✓ reset in place: app, privacy grants, keychain\(apps)")
        }
        ArmadorLog.output.info("✓ sim ready: \(udid)")
    }

    /// The decision for the typed platform and flags, its refusal as a usage error.
    private func decision() throws -> SimulatorResetDecision {
        do {
            return try SimulatorResetDecision(platform: platform, full: full, light: light)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// Boots the watch's companion phone, first so the pair is up when the watch boots, and gives it the
    /// light reset: never the full one, which would drop it out of the pair.
    private func resetCompanion(bundleIdentifiers: [String],
                                environment: [String: String],
                                developerDirectory: DeveloperDirectory) async throws {
        let phone = try await SimulatorEnsure.companion(environment: environment)
        try await SimulatorBoot.bootAndWait(udid: phone.udid, target: phone.target, developerDirectory: developerDirectory)
        try await SimulatorAppReset.reset(udid: phone.udid, bundleIdentifiers: bundleIdentifiers, environment: environment)
        let apps = bundleIdentifiers.isEmpty ? "" : " (\(bundleIdentifiers.joined(separator: ", ")))"
        ArmadorLog.output.info("✓ paired phone reset in place: \(phone.target.device)\(apps)")
    }

    /// What the default scheme installs on the phone, app first: the iOS app a watch app pairs with.
    private func defaultSchemeBundleIdentifiers() throws -> [String] {
        let facts = try FactsAccess.facts()
        return facts.installedBundleIdentifiers(ofScheme: facts.defaultScheme, platform: .iOS)
    }

    /// What the scheme installs on this platform's device, app first, from the gathered facts; an unknown
    /// scheme stops the command.
    private func schemeBundleIdentifiers() throws -> [String] {
        let facts = try FactsAccess.facts()
        let schemeName = scheme ?? facts.defaultScheme
        guard facts.scheme(named: schemeName) != nil else {
            throw ValidationError("--scheme: no scheme '\(schemeName)' (known: \(facts.schemeNames.joined(separator: ", ")))")
        }
        return facts.installedBundleIdentifiers(ofScheme: schemeName, platform: platform)
    }
}
