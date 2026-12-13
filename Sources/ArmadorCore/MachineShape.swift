//
//  MachineShape.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The host machine's shape: identity, capacity, toolchain, and the worker cap those imply.
///
/// A hosted VM label can hide two different machines, so `armador machine` prints the shape on its
/// own and `armador test` prints its one-line worker rendering in every lane's log. Only
/// ``current(environment:workerCap:maxWorkers:)`` reads this machine.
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
    /// `DEVELOPER_DIR` when the environment sets it, else `nil`. Under `mise run` it comes from
    /// `.env.local`, which `armador xcode-pin` writes from the `XCODE_VERSION` pin.
    ///
    /// > Important: The shape is an in-process read that never shells out, so an absent variable is
    /// > reported as "not set" rather than resolved. Whether the pin and the toolchain agree is
    /// > ``ToolchainPinCheck``'s question.
    public let developerDirectory: String?
    /// The worker cap for a simulator lane, together with the inputs it was computed from.
    public let workerCap: WorkerCap.Resolution
    /// The crash-dialog mode, which only `armador machine` reads (through `defaults`, macOS only) and
    /// sets; nil elsewhere, and then absent from the JSON.
    public var crashReporterDialog: CrashReporterDialogSetting?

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

    /// Every fact injected, so a test can render a machine this process is not on.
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
    /// none), so both commands render the same object. `maxWorkers` is the caller's `--max-workers`
    /// value; no environment variable sets it.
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

    /// The JSON report: the stable `Codable` shape with sorted keys. No trailing newline.
    public func jsonReport() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(self)
        // JSONEncoder emits UTF-8, so the `{}` fallback is unreachable.
        return String(bytes: data, encoding: .utf8) ?? "{}"
    }
}
