//
//  SimLogsCommand.swift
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

/// `armador sim-logs` — archives the app's unified-log trace, metadata intact, from the checkout's
/// simulator or, for `macos`, this Mac's own log (the macOS app is a host process).
///
/// It neither builds, launches nor boots, so it is safe against a session in progress. It reads the
/// device `run` resolves; `--udid` names another, such as the one an Xcode run targets
/// (specs/build-and-commands.md § Run, screenshot, inspect).
struct SimLogsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-logs",
        abstract: "Archive the app's unified-log trace (full metadata): the checkout's simulator, or this Mac.",
        discussion: """
        ios | visionos | tvos reads the checkout's simulator, which must be booted, into \
        tmp/sim-logs/<datetime>.ndjson; macos reads this Mac's own unified log into \
        tmp/host-logs/<datetime>.ndjson. --udid reads another simulator; where the environment names none \
        for the platform, the single booted one is read. All other options behave identically on both arms.

        Two ceilings that apply to BOTH arms: print() output never enters os_log — only Logger is \
        recoverable — and .debug/.info entries need explicit flags (this command always passes \
        --info --debug), without which a capture reads as "the app logged nothing".

        They differ on recovery after the fact: the simulator's .debug/.info lines are not persisted, so \
        the app must still be running and the interactions must sit inside --since; the host's log show \
        CAN recover a finished macOS session's .info/.debug lines.
        """
    )

    @Argument(help: PlatformCommand.simLogs.help("Where to read",
                                                 note: "macos reads this Mac's own log, the others the checkout's simulator."),
              completion: PlatformCommand.simLogs.completion,
              transform: PlatformCommand.simLogs.parse)
    var platform: Platform = .iOS

    @Option(name: .long, help: "Simulator UDID to read (default: the checkout's simulator). Ignored for macos.")
    var udid: String?

    @Option(name: .long, help: "Process name to scope the predicate to.")
    var process: String = ReleaseConfig.scheme

    @Option(name: .long, help: "Narrow to one of the app's own Logger subsystems, e.g. FeatureSearch.")
    var subsystem: String?

    @Option(name: .long, help: "How far back to read, in `log show --last` syntax (30s, 45m, 2h).")
    var since: String = "30m"

    @Option(name: .long, help: "Entry rendering: ndjson (full metadata, archivable) | syslog (readable, lossy).")
    var style: String = SimulatorLogPlan.Style.ndjson.rawValue

    /// The default `ios` is checked as well: an app without iOS has no iOS simulator log to read.
    func validate() throws {
        try platform.requireRunSupport(by: .simLogs)
        try platform.requireDeclared()
    }

    func run() async throws {
        guard let style = SimulatorLogPlan.Style(rawValue: style) else {
            throw ValidationError(
                "--style must be one of: \(SimulatorLogPlan.Style.allCases.map(\.rawValue).joined(separator: " | "))"
            )
        }
        let predicate = SimulatorLogPlan.predicate(process: process, subsystem: subsystem)
        let source: SimulatorLogPlan.Source
        let output: String
        let origin: String
        switch platform {
        case .iOS,
             .visionOS,
             .tvOS:
            let device = try await resolveDevice()
            source = .simulator
            origin = "\(device.name) (\(device.runtime))"
            output = try await Shell.run("xcrun",
                                         SimulatorLogPlan.logShowArguments(udid: device.udid,
                                                                           predicate: predicate,
                                                                           since: since,
                                                                           style: style),
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false)
        case .macOS:
            source = .host
            origin = "this Mac"
            output = try await Shell.run("log",
                                         SimulatorLogPlan.hostLogShowArguments(predicate: predicate,
                                                                               since: since,
                                                                               style: style),
                                         echo: false,
                                         stream: false,
                                         mergeStandardError: false)
        case .watchOS:
            // `validate()` refuses watchOS first.
            throw ValidationError(PlatformSupportError(platform: platform, command: "sim-logs").description)
        }

        let path = SimulatorLogPlan.archivePath(timestamp: SimulatorLogPlan.timestamp(for: Date()),
                                                style: style,
                                                source: source)
        try FileManager.default.createDirectory(atPath: source.directory,
                                                withIntermediateDirectories: true)
        try output.write(toFile: path, atomically: true, encoding: .utf8)

        // An empty capture (a wrong --process, a too-short --since) still exits 0, so say so. `log show`'s
        // "Filtering the log data…" banner goes to stderr, which is not captured, so it is neither the
        // archive's first line nor an entry; blank lines are not entries either.
        let entries = output.split(separator: "\n").count { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        ArmadorLog.output.info("✓ \(path) — \(entries) entries · \(origin) · last \(since)")
        if entries == 0 {
            let hint = source == .simulator
                ? "is the app running, and is --since long enough?"
                : "did the app run on THIS Mac inside --since, and does it log through Logger (print() is not in os_log)?"
            ArmadorLog.diagnostics.warning("sim-logs: nothing matched \(predicate) — \(hint)")
        }
    }

    /// The simulator to read (`SimulatorLogPlan.device(udid:checkout:booted:)`). A checkout's simulator with
    /// nothing to read is a state of the machine, so it stops with exit 1, as `crashes` does; a choice only
    /// `--udid` can settle is a usage error.
    private func resolveDevice() async throws -> SimulatorLogPlan.BootedDevice {
        let checkout = udid == nil ? try await checkoutDevice() : nil
        let list = try await Shell.run("xcrun", ["simctl", "list", "devices", "booted"], echo: false, stream: false)
        do {
            return try SimulatorLogPlan.device(udid: udid,
                                               checkout: checkout,
                                               booted: SimulatorLogPlan.bootedDevices(inListOutput: list))
        } catch {
            switch error {
            case .checkoutDeviceMissing,
                 .checkoutDeviceNotBooted:
                try CheckFailure.stop(["✗ sim-logs: \(error.description)"])
            case .nothingBooted,
                 .severalBooted:
                throw ValidationError(error.description)
            }
        }
    }

    /// The checkout's simulator for the platform, never created or booted; nil when the environment does not
    /// name one, as in a call without mise's environment.
    private func checkoutDevice() async throws -> SimulatorLogPlan.CheckoutDevice? {
        let environment = ProcessInfo.processInfo.environment
        guard let target = try? SimulatorList.target(for: platform, environment: environment) else {
            return nil
        }
        return try await SimulatorLogPlan.CheckoutDevice(
            name: target.device,
            udid: SimulatorEnsure.existingUDID(for: platform, environment: environment)
        )
    }
}
