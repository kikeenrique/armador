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
/// light reset in place by default, the full reset for visionOS (``SimulatorResetDecision``;
/// specs/testing-strategy.md § UI-test lane).
struct SimResetCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-reset",
        abstract: "Reset the platform's canonical simulator for a UI-test run: light in place, full for visionOS.",
        discussion: """
        light (the default but on visionOS): boots the device if it is off, never shuts it down, then \
        uninstalls the scheme's app and extensions, resets their privacy grants and resets the keychain. \
        full (the default on visionOS): shutdown and factory erase, as sim-erase, then boot. --full and \
        --light force either on any platform.
        """
    )

    @Argument(help: "Platform whose canonical simulator to reset: ios | visionos.")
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
        try platform.requireDeclared()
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
        // The device belongs to an Xcode's CoreSimulator world, so every step is issued by the pinned one.
        let (developerDirectory, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        let environment = try device?.applied(to: toolchainEnvironment) ?? toolchainEnvironment
        ArmadorLog.output.info("\(decision.line)")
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

    /// What the scheme installs, app first, from the gathered facts; an unknown scheme stops the command.
    private func schemeBundleIdentifiers() throws -> [String] {
        let facts = try FactsAccess.facts()
        let schemeName = scheme ?? facts.defaultScheme
        guard facts.scheme(named: schemeName) != nil else {
            throw ValidationError("--scheme: no scheme '\(schemeName)' (known: \(facts.schemeNames.joined(separator: ", ")))")
        }
        return facts.installedBundleIdentifiers(ofScheme: schemeName)
    }
}
