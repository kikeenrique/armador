//
//  CrashesCommand.swift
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

/// `armador crashes` — the app's crashes, read by `manzanero crashes` (`CrashesInvocation`;
/// `reference/commands.md`). armador resolves the scheme's bundle identifiers and the checkout's
/// simulator; manzanero's receipt reaches stdout unchanged and its exit code is armador's.
struct CrashesCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "crashes",
        abstract: "The app's crashes on this Mac or the checkout's simulator, through manzanero crashes (JSON).",
        discussion: """
        macos reads the Mac's own processes (manzanero crashes --mac); ios, visionos and tvos read the \
        checkout's simulator, which is not booted or touched. One --bundle per identifier of the scheme's \
        app and extensions. --since, --limit, --symbols and --fail-on-crash pass to manzanero as typed; it \
        validates them and owns their defaults. Exit 0 with or without crashes; 2 under --fail-on-crash when \
        one is in the window. Needs manzanero \(CrashesInvocation.lowestManzanero) or later.
        """
    )

    @Argument(.crashes, "Whose crashes", note: "macos reads this Mac's, the others the checkout's simulator's.")
    var platform: Platform

    @Argument(help: "Scheme whose app and extensions to look for (default: \(ReleaseConfig.scheme)).")
    var scheme: String = ReleaseConfig.scheme

    /// The iOS device to read instead of the canonical iPhone, as `armador test --device` names it.
    @Option(name: .customLong("device"), help: "iOS device to read: iphone (default) | ipad | duo-cover | duo-inner.")
    var device: TestDevice?

    @Option(name: .customLong("since"), help: "manzanero's window: a duration (30s, 90m, 24h, 7d) or an ISO-8601 date.")
    var since: String?

    @Option(name: .customLong("limit"), help: "manzanero's frames per group.")
    var limit: String?

    @Option(name: .customLong("symbols"), help: "A .dSYM, .app or binary manzanero resolves frames with.")
    var symbols: String?

    @Flag(name: .customLong("fail-on-crash"), help: "Exit 2 when a crash of the app is in the window.")
    var failOnCrash: Bool = false

    func validate() throws {
        try platform.requireRunSupport(by: .crashes)
        try platform.requireDeclared(scheme: scheme)
        if let refusal = device?.refusal(platform: platform) {
            throw ValidationError(refusal)
        }
    }

    func run() async throws {
        let bundleIdentifiers = try schemeBundleIdentifiers()
        try await requireManzanero()
        let udid = try await simulatorUDID()
        guard let target = CrashesInvocation.target(platform: platform, simulatorUDID: udid) else {
            throw ValidationError("internal: \(platform.rawValue) resolved no simulator")
        }
        let invocation = CrashesInvocation(target: target,
                                           bundleIdentifiers: bundleIdentifiers,
                                           since: since,
                                           limit: limit,
                                           symbols: symbols,
                                           failOnCrash: failOnCrash)
        // The receipt is data: captured whole and printed raw, so no log line enters stdout, and
        // manzanero's own stderr passes straight through.
        do {
            let receipt = try await Shell.run("manzanero",
                                              invocation.arguments,
                                              stream: false,
                                              mergeStandardError: false)
            print(receipt, terminator: "")
        } catch let error as CommandError {
            // `--fail-on-crash`'s exit 2 still carries the receipt, so it is printed before the exit.
            print(error.output, terminator: "")
            throw ExitCode(error.exitCode)
        }
    }

    /// What the scheme installs on the platform, app first, from the gathered facts; a scheme that installs
    /// nothing there has no crash armador can name, so it stops before manzanero runs.
    private func schemeBundleIdentifiers() throws -> [String] {
        let facts = try FactsAccess.facts()
        guard facts.scheme(named: scheme) != nil else {
            throw ValidationError("no scheme '\(scheme)' (known: \(facts.schemeNames.joined(separator: ", ")))")
        }
        let identifiers = CrashesInvocation.bundleIdentifiers(ofScheme: scheme, platform: platform, facts: facts)
        guard !identifiers.isEmpty else {
            try CheckFailure.stop([
                "✗ crashes: the scheme \(scheme) installs no app or extension on \(platform.rawValue), so it has no crash to read"
            ])
        }
        return identifiers
    }

    /// Stops with one line when manzanero is missing or older than the first one with `crashes`, which
    /// would otherwise fail on an unknown subcommand.
    private func requireManzanero() async throws {
        let output = try? await Shell.run("manzanero", ["--version"], echo: false, stream: false)
        let found = output.flatMap(CrashesInvocation.manzaneroVersion(fromOutput:))
        if let line = CrashesInvocation.manzaneroStopLine(found: found) {
            try CheckFailure.stop([line])
        }
    }

    /// The checkout's simulator for the platform, nil for macOS; a device not created yet has run nothing,
    /// so it stops rather than being created.
    private func simulatorUDID() async throws -> String? {
        guard platform != .macOS else {
            return nil
        }
        let (_, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        let environment = try device?.applied(to: toolchainEnvironment) ?? toolchainEnvironment
        guard let udid = try await SimulatorEnsure.existingUDID(for: platform, environment: environment) else {
            let name = (try? SimulatorList.target(for: platform, environment: environment).device) ?? platform.rawValue
            try CheckFailure.stop(["✗ crashes: no simulator \(name) exists yet, so nothing has run on it"])
        }
        return udid
    }
}
