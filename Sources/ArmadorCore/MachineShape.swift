//
//  MachineShape.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The host's shape as FACTS — model, chip, cores, RAM, macOS, the `--max-workers` override and
//  the worker cap a simulator lane would resolve to. It started life as one line inside `armador
//  test` (TC-69), which is the wrong home: a hosted VM label like `mac_mini_m2` hides two different
//  machines, and that is worth asking about on its own, not only while a suite runs. `armador
//  machine` prints this; `armador test` keeps printing the one-line worker rendering so the shape and
//  each lane's durations correlate in the SAME log — one code path, two call sites, never two
//  renderings of the same facts.
//
//  Pure and `Codable`: the memberwise initializer takes every input, so rendering is unit-testable
//  without a host, and `current(environment:workerCap:)` is the only part that reads this machine.
//

import Foundation

/// The host machine's shape: identity, capacity, toolchain, and the worker cap those imply.
///
/// > Note: `workerCap` carries the worker-cap answer *and* its inputs (``WorkerCap/Resolution``), and
/// > is the single rendering of that line — ``workerSummary`` forwards to it so `armador test` and
/// > `armador machine` can never disagree.
public struct MachineShape: Sendable, Codable, Equatable {
    /// Hardware model identifier (`hw.model`), e.g. `Mac16,10`.
    public let model: String
    /// CPU brand string (`machdep.cpu.brand_string`), e.g. `Apple M4 Pro`.
    public let chip: String
    /// Physical cores (`hw.physicalcpu`), performance and efficiency together.
    public let totalCores: Int
    /// Performance cores (`hw.perflevel0.physicalcpu`) — the half of the cap that scales with the CPU.
    public let performanceCores: Int
    /// Physical memory rounded down to whole gigabytes.
    public let physicalMemoryGB: Int
    /// Host OS version as `major.minor.patch`, e.g. `26.0.1`.
    public let operatingSystemVersion: String
    /// `DEVELOPER_DIR` when the environment sets it, else `nil`. Under `mise run` it is always set:
    /// `mise.toml` `[env]` derives it from the branch's `XCODE_VERSION` pin.
    ///
    /// > Important: the SHAPE stays a pure in-process read — nothing here shells out, so an absent
    /// > variable is reported as "not set" rather than resolved. Whether the pin and the toolchain
    /// > that answers AGREE is a separate question, asked by `armador machine`'s pin check
    /// > (``ToolchainPinCheck``) right after this report is printed.
    public let developerDirectory: String?
    /// The worker cap for a simulator lane, together with the inputs it was computed from.
    public let workerCap: WorkerCap.Resolution

    /// The one-line worker rendering `armador test` prints as `▶ machine: …`, e.g.
    /// `workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)`.
    public var workerSummary: String {
        workerCap.summary
    }

    /// The human report: one aligned `key: value` line per fact, newline-separated, no trailing newline.
    public var humanReadable: String {
        let rows = [
            ("model", model),
            ("chip", chip),
            ("cores", "\(totalCores) (\(performanceCores) performance)"),
            ("memory", "\(physicalMemoryGB) GB"),
            ("macOS", operatingSystemVersion),
            ("DEVELOPER_DIR", developerDirectory ?? "not set (run under `mise run` / `mise exec`)"),
            ("--max-workers", workerCap.override.map(String.init) ?? "none"),
            ("worker cap", workerSummary)
        ]
        let width = rows.map(\.0.count).max() ?? 0
        return rows
            .map { "\(($0.0 + ":").padding(toLength: width + 2, withPad: " ", startingAt: 0))\($0.1)" }
            .joined(separator: "\n")
    }

    /// Every fact injected — the initializer tests use to render a machine this process is not on.
    public init(model: String,
                chip: String,
                totalCores: Int,
                performanceCores: Int,
                physicalMemoryGB: Int,
                operatingSystemVersion: String,
                developerDirectory: String?,
                workerCap: WorkerCap.Resolution) {
        self.model = model
        self.chip = chip
        self.totalCores = totalCores
        self.performanceCores = performanceCores
        self.physicalMemoryGB = physicalMemoryGB
        self.operatingSystemVersion = operatingSystemVersion
        self.developerDirectory = developerDirectory
        self.workerCap = workerCap
    }

    /// Read this host. `workerCap` defaults to the cap a parallel simulator lane would resolve to;
    /// `armador test` passes its own resolution instead (a native macOS or `--no-parallel` run has
    /// none), so both commands render the same object. `maxWorkers` is the `--max-workers` value the
    /// caller carries — **never** an environment read: `TEST_MAX_WORKERS` was retired on 2026-09-10.
    public static func current(environment: [String: String] = ProcessInfo.processInfo.environment,
                               workerCap: WorkerCap.Resolution? = nil,
                               maxWorkers: Int? = nil) -> MachineShape {
        let memoryBytes = SystemInfo.memoryBytes
        let performanceCores = SystemInfo.performanceCores
        let resolved = workerCap ?? WorkerCap.resolution(override: maxWorkers,
                                                         performanceCores: performanceCores,
                                                         memoryBytes: memoryBytes)
        let version = ProcessInfo.processInfo.operatingSystemVersion
        return MachineShape(
            model: SystemInfo.hardwareModel ?? "unknown",
            chip: SystemInfo.cpuBrand ?? "unknown",
            totalCores: SystemInfo.physicalCores,
            performanceCores: performanceCores,
            physicalMemoryGB: Int(memoryBytes / (1024 * 1024 * 1024)),
            operatingSystemVersion: "\(version.majorVersion).\(version.minorVersion).\(version.patchVersion)",
            developerDirectory: environment["DEVELOPER_DIR"],
            workerCap: resolved
        )
    }

    /// The JSON report: the stable `Codable` shape, sorted keys, ready for a CI log or a later
    /// correlation script. No trailing newline.
    public func jsonReport() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        // JSONEncoder emits UTF-8 by construction, so the decode cannot fail; `{}` is an unreachable
        // fallback kept only so the report has no optional to unwrap at the call site.
        return String(bytes: data, encoding: .utf8) ?? "{}"
    }
}
