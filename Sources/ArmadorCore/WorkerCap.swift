//
//  WorkerCap.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The parallel-testing worker cap: the tighter of a CPU bound and a memory bound, because each worker
/// boots a whole simulator clone and a small-RAM box is OOM-killed long before it runs out of cores.
///
/// Pure; the live reads are `SystemInfo`'s. The override is `armador test --max-workers`, never an
/// environment variable (ADR-0006). Why each bound and the direct-on-device rule for a cap of one:
/// `specs/testing-strategy.md` § Run profile & performance.
public enum WorkerCap {
    /// The worker cap together with the capacity facts it was computed from — carried by
    /// ``MachineShape`` and printed by `armador test` and `armador machine`, so a CI log records the
    /// VM it ran on, not just the resulting flag.
    ///
    /// > Note: `workers == nil` means "no `-maximum-parallel-testing-workers` flag": either
    /// > xcodebuild auto-sizes (an override of `0` or less) or no cap applies at all
    /// > (``notApplicableReason``).
    public struct Resolution: Sendable, Codable, Equatable {
        /// Performance cores reported by the host (`SystemInfo.performanceCores`).
        public let performanceCores: Int
        /// Physical memory reported by the host, rounded down to whole gigabytes.
        public let physicalMemoryGB: Int
        /// The `--max-workers` value the invocation carried, or `nil` when the option was not passed.
        public let override: Int?
        /// CPU bound: performance cores clamped to `1…8`.
        public let cpuCap: Int
        /// Memory bound: `(RAM_GB − 2) / 3`, floored at 2.
        public let memoryCap: Int
        /// The resolved worker count, or `nil` when no `-maximum-parallel-testing-workers` is passed.
        public let workers: Int?
        /// Why no `-maximum-parallel-testing-workers` is passed — native macOS runs in-process,
        /// `--no-parallel` runs on the device, and a cap that resolved to exactly one worker drops the
        /// clone too — or `nil` when the cap was computed and the flags are passed.
        public let notApplicableReason: String?

        /// One log line carrying both the answer and its inputs, e.g.
        /// `workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)`.
        ///
        /// A run with no cap says so and names why — `workers=n/a (perf cores 10, RAM 32 GB — native
        /// macOS, in-process)` — and a run that HAD a cap but dropped the clones because it came out
        /// at one worker (``WorkerCap/directOnDevice(_:)``) keeps its bounds beside the reason, since
        /// those bounds are what explains the mode: `workers=n/a (perf cores 12 → cap 8, RAM 36 GB →
        /// cap 11, override 1 — resolved cap 1, direct on device)`.
        public var summary: String {
            let shape = "perf cores \(performanceCores)"
            let ram = "RAM \(physicalMemoryGB) GB"
            let inputs = cpuCap > 0
                ? "\(shape) → cap \(cpuCap), \(ram) → cap \(memoryCap), override \(override.map(String.init) ?? "none")"
                : "\(shape), \(ram)"
            if let notApplicableReason {
                return "workers=n/a (\(inputs) — \(notApplicableReason))"
            }
            let resolved = workers.map(String.init) ?? "auto"
            return "workers=\(resolved) (\(inputs))"
        }

        init(performanceCores: Int,
             physicalMemoryGB: Int,
             override: Int?,
             cpuCap: Int,
             memoryCap: Int,
             workers: Int?,
             notApplicableReason: String? = nil) {
            self.performanceCores = performanceCores
            self.physicalMemoryGB = physicalMemoryGB
            self.override = override
            self.cpuCap = cpuCap
            self.memoryCap = memoryCap
            self.workers = workers
            self.notApplicableReason = notApplicableReason
        }
    }

    /// Rendered in the `▶ machine:` line when a simulator lane resolved to exactly ONE worker and is
    /// therefore run direct on the destination device rather than on a clone.
    ///
    /// Worded like the `--no-parallel` reason `armador test` renders, so both routes to the same run
    /// mode read alike in a log.
    public static let directOnDeviceReason = "resolved cap 1, direct on device"

    private static let bytesPerGB: Int64 = 1_073_741_824

    /// Resolve the worker count. `override` is the `armador test --max-workers` value: `nil` (option
    /// not passed) → dynamic sizing; `0` or less → `nil` (let xcodebuild auto-size); a positive number
    /// → that number.
    public static func resolve(override: Int?, performanceCores: Int, memoryBytes: Int64) -> Int? {
        resolution(override: override, performanceCores: performanceCores, memoryBytes: memoryBytes).workers
    }

    /// Resolve the worker count *and* the inputs it came from, for the one machine-shape line
    /// `armador test` prints before every xcodebuild invocation.
    public static func resolution(override: Int?,
                                  performanceCores: Int,
                                  memoryBytes: Int64) -> Resolution {
        // CPU bound: performance cores (a failed read falls back to 4 in SystemInfo), hard cap 8.
        let cpuCap = min(max(performanceCores, 1), 8)

        // Memory bound: ~3 GB per worker, reserving 2 GB for the host (xcodebuild + CoreSimulator +
        // OS). Floored at 2 so a normal CI box is never throttled to serial, and so a failed read
        // (memoryBytes = 0) falls back to a safe 2 rather than 0.
        let memoryGB = Int(memoryBytes / bytesPerGB)
        let usableGB = memoryGB > 2 ? memoryGB - 2 : memoryGB
        let memoryCap = max(usableGB / 3, 2)

        let workers: Int? = if let override {
            override > 0 ? override : nil
        } else {
            max(min(cpuCap, memoryCap), 1)
        }

        return Resolution(performanceCores: performanceCores,
                          physicalMemoryGB: memoryGB,
                          override: override,
                          cpuCap: cpuCap,
                          memoryCap: memoryCap,
                          workers: workers)
    }

    /// Whether a resolved worker count means the lane should run DIRECT on the destination device
    /// instead of on parallel clones — true for exactly one worker.
    ///
    /// One worker on a clone runs the same tests in the same order as no clone, but waits for a fresh
    /// device to become ready (unbounded under host load) and buffers every test line to the end of
    /// the session. `0` (auto-size) and 2+ keep their clones.
    public static func runsDirectOnDevice(workers: Int?) -> Bool {
        workers == 1
    }

    /// Re-render a resolution whose cap came out at exactly `1` as a direct-on-device run: no
    /// `-maximum-parallel-testing-workers`, and a `▶ machine:` line that says which mode ran.
    ///
    /// The capacity inputs and the `--max-workers` override are kept, unlike
    /// ``notApplicable(reason:performanceCores:memoryBytes:)``, because they are what explains the
    /// mode: the box, or a typed `--max-workers=1`, asked for one worker.
    public static func directOnDevice(_ resolution: Resolution) -> Resolution {
        Resolution(performanceCores: resolution.performanceCores,
                   physicalMemoryGB: resolution.physicalMemoryGB,
                   override: resolution.override,
                   cpuCap: resolution.cpuCap,
                   memoryCap: resolution.memoryCap,
                   workers: nil,
                   notApplicableReason: directOnDeviceReason)
    }

    /// The machine shape for a run where no cap applies — native macOS tests (in-process, no
    /// simulator clones) and `--no-parallel` simulator runs. `reason` is rendered verbatim.
    public static func notApplicable(reason: String,
                                     performanceCores: Int,
                                     memoryBytes: Int64) -> Resolution {
        Resolution(performanceCores: performanceCores,
                   physicalMemoryGB: Int(memoryBytes / bytesPerGB),
                   override: nil,
                   cpuCap: 0,
                   memoryCap: 0,
                   workers: nil,
                   notApplicableReason: reason)
    }
}
