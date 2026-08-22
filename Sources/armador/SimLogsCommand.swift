//
//  SimLogsCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-logs` — archive the running app's unified-log trace from the booted simulator into
//  `tmp/sim-logs/<yyyyMMdd-HHmmss>.ndjson`, metadata intact (ADR-0022; the shim is mise/tasks/sim-logs).
//
//  Reads what the DEBUG SESSION already produced — it neither builds nor launches, so it is safe to run
//  against a session a human is in the middle of. The device defaults to whatever is booted (an Xcode
//  run targets that, which need NOT be the pinned SIM_DEVICE_* device `armador run`/`sim-erase`
//  resolve), so this command deliberately does NOT reuse their env-pinned resolution.
//
//  CEILING: the unified log is a ring buffer. `--since` is a REQUEST, not a guarantee — a long or
//  chatty session evicts its own beginning, and `print()` output never enters os_log at all
//  (SimulatorLogPlan's header). A capture that comes back short is usually eviction, not a bug here.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct SimLogsCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-logs",
        abstract: "Archive the booted simulator app's unified-log trace (full metadata) to tmp/sim-logs/."
    )

    @Option(name: .long, help: "Simulator UDID to read (default: the booted device).")
    var udid: String?

    @Option(name: .long, help: "Process name to scope the predicate to.")
    var process: String = ReleaseConfig.scheme

    @Option(name: .long, help: "Narrow to one of the app's own Logger subsystems, e.g. FeatureSearch.")
    var subsystem: String?

    @Option(name: .long, help: "How far back to read, in `log show --last` syntax (30s, 45m, 2h).")
    var since: String = "30m"

    @Option(name: .long, help: "Entry rendering: ndjson (full metadata, archivable) | syslog (readable, lossy).")
    var style: String = SimulatorLogPlan.Style.ndjson.rawValue

    func run() throws {
        guard let style = SimulatorLogPlan.Style(rawValue: style) else {
            throw ValidationError(
                "--style must be one of: \(SimulatorLogPlan.Style.allCases.map(\.rawValue).joined(separator: " | "))"
            )
        }
        let device = try resolveDevice()
        let predicate = SimulatorLogPlan.predicate(process: process, subsystem: subsystem)
        let output = try Shell.run("xcrun",
                                   SimulatorLogPlan.logShowArguments(udid: device.udid,
                                                                     predicate: predicate,
                                                                     since: since,
                                                                     style: style),
                                   echo: false,
                                   stream: false)

        let path = SimulatorLogPlan.archivePath(timestamp: SimulatorLogPlan.timestamp(for: Date()), style: style)
        try FileManager.default.createDirectory(atPath: SimulatorLogPlan.directory,
                                                withIntermediateDirectories: true)
        try output.write(toFile: path, atomically: true, encoding: .utf8)

        // An empty capture is the common outcome of a wrong --process or a too-short --since, and it
        // exits 0 either way, so say so rather than leaving a 0-byte file to be discovered later.
        let entries = output.split(separator: "\n").count
        print("✓ \(path) — \(entries) entries · \(device.name) (\(device.runtime)) · last \(since)")
        if entries == 0 {
            FileHandle.standardError
                .write(Data("sim-logs: nothing matched \(predicate) — is the app running, and is --since long enough?\n".utf8))
        }
    }

    /// The device to read: an explicit `--udid` verbatim, else the single booted one. Two booted
    /// devices is ambiguous rather than a coin flip, so it asks instead of guessing.
    private func resolveDevice() throws -> SimulatorLogPlan.BootedDevice {
        let list = try Shell.run("xcrun", ["simctl", "list", "devices", "booted"], echo: false, stream: false)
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
