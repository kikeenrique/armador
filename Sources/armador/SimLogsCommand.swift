//
//  SimLogsCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-logs [platform]` — archive the app's unified-log trace, metadata intact, into
//  `tmp/sim-logs/<yyyyMMdd-HHmmss>.ndjson` (ios/visionos) or `tmp/host-logs/…` (macos). ADR-0022; the
//  shim is mise/tasks/sim-logs.
//
//  ONE TASK, TWO SOURCES. `ios`/`visionos` read the booted SIMULATOR via `simctl spawn … log show`;
//  `macos` reads THIS Mac's own unified log via `log show`, because the macOS app is a host process
//  and no simulator holds its trace. Every option (`--process`, `--subsystem`, `--since`, `--style`)
//  and the ndjson archive behaviour are identical on both arms. The platform argument defaults to
//  `ios`, so a bare `mise run sim-logs` behaves exactly as it always has.
//
//  Reads what the DEBUG SESSION already produced — it neither builds nor launches, so it is safe to run
//  against a session a human is in the middle of. The device defaults to whatever is booted (an Xcode
//  run targets that, which need NOT be the pinned SIM_DEVICE_* device `armador run`/`sim-erase`
//  resolve), so this command deliberately does NOT reuse their env-pinned resolution.
//
//  CEILINGS. `print()` output never enters os_log on EITHER arm — only `Logger` is recoverable — and
//  `.debug`/`.info` are off by default in `log show`, so the flags this command always passes are what
//  keep a capture from reading as "the app logged nothing". The simulator arm additionally needs the
//  app to still be running and the window to be recent: its `.debug`/`.info` lines are not persisted,
//  so `--since` is a request a chatty session evicts (gotchas.md § "A sim session's debug logs CANNOT
//  be collected after the fact"). The host arm does NOT share that limit — `log show` on the Mac
//  recovered a finished session's `.info`/`.debug` lines while diagnosing B4 P46.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimLogsCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-logs",
        abstract: "Archive the app's unified-log trace (full metadata): booted simulator, or this Mac.",
        discussion: """
        ios | visionos reads the booted simulator into tmp/sim-logs/<datetime>.ndjson; macos reads this \
        Mac's own unified log into tmp/host-logs/<datetime>.ndjson. All other options behave identically \
        on both arms.

        Two ceilings that apply to BOTH arms: print() output never enters os_log — only Logger is \
        recoverable — and .debug/.info entries need explicit flags (this command always passes \
        --info --debug), without which a capture reads as "the app logged nothing".

        They differ on recovery after the fact: the simulator's .debug/.info lines are not persisted, so \
        the app must still be running and the interactions must sit inside --since; the host's log show \
        CAN recover a finished macOS session's .info/.debug lines.
        """
    )

    @Argument(help: "Where to read: ios | visionos (the booted simulator) | macos (this Mac's own log).")
    var platform: Platform = .iOS

    @Option(name: .long, help: "Simulator UDID to read (default: the booted device). Ignored for macos.")
    var udid: String?

    @Option(name: .long, help: "Process name to scope the predicate to.")
    var process: String = ReleaseConfig.scheme

    @Option(name: .long, help: "Narrow to one of the app's own Logger subsystems, e.g. FeatureSearch.")
    var subsystem: String?

    @Option(name: .long, help: "How far back to read, in `log show --last` syntax (30s, 45m, 2h).")
    var since: String = "30m"

    @Option(name: .long, help: "Entry rendering: ndjson (full metadata, archivable) | syslog (readable, lossy).")
    var style: String = SimulatorLogPlan.Style.ndjson.rawValue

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
             .visionOS:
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
        }

        let path = SimulatorLogPlan.archivePath(timestamp: SimulatorLogPlan.timestamp(for: Date()),
                                                style: style,
                                                source: source)
        try FileManager.default.createDirectory(atPath: source.directory,
                                                withIntermediateDirectories: true)
        try output.write(toFile: path, atomically: true, encoding: .utf8)

        // An empty capture is the common outcome of a wrong --process or a too-short --since, and it
        // exits 0 either way, so say so rather than leaving a 0-byte file to be discovered later.
        // `log show` writes its "Filtering the log data using …" banner to **stderr**, which used to
        // share the capture pipe: it became the archive's first line (so `jq -c .` failed on a file
        // whose whole point is being re-filterable) and it counted as an entry, so a capture that
        // matched nothing reported "1 entries" and never reached the hint below (B4 P80). stderr now
        // passes through to this process's stderr instead, and blank lines are not entries.
        let entries = output.split(separator: "\n").count { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
        ArmadorLog.output.info("✓ \(path) — \(entries) entries · \(origin) · last \(since)")
        if entries == 0 {
            let hint = source == .simulator
                ? "is the app running, and is --since long enough?"
                : "did the app run on THIS Mac inside --since, and does it log through Logger (print() is not in os_log)?"
            ArmadorLog.diagnostics.warning("sim-logs: nothing matched \(predicate) — \(hint)")
        }
    }

    /// The device to read: an explicit `--udid` verbatim, else the single booted one. Two booted
    /// devices is ambiguous rather than a coin flip, so it asks instead of guessing.
    private func resolveDevice() async throws -> SimulatorLogPlan.BootedDevice {
        let list = try await Shell.run("xcrun", ["simctl", "list", "devices", "booted"], echo: false, stream: false)
        let booted = SimulatorLogPlan.bootedDevices(inListOutput: list)
        if let udid {
            return booted.first { $0.udid == udid }
                ?? SimulatorLogPlan.BootedDevice(name: "device", udid: udid, runtime: "unlisted")
        }
        guard let device = booted.first else {
            throw ValidationError("no booted simulator — start one (or pass --udid)")
        }
        guard booted.count == 1 else {
            let names = booted.map { "\($0.name) (\($0.runtime)) \($0.udid)" }.joined(separator: "\n  ")
            throw ValidationError("\(booted.count) booted simulators — pass --udid:\n  \(names)")
        }
        return device
    }
}
