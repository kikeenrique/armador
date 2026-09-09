//
//  WorkerCap.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The parallel-testing worker cap (from mise/lib/test-common.sh `resolve_worker_flag`): the TIGHTER
//  of a CPU bound and a MEMORY bound. Each worker boots a full simulator clone + app/UITest host +
//  GPU-bound snapshot renders (~3 GB peak), so the right cap depends on RAM, not just cores — on the
//  8 GB Codemagic M2 mini the CPU bound alone drove 4 clones and the test runners were OOM-killed
//  mid-run ("Lost connection to test process" → exit 134 with every test passing). Memory-aware
//  sizing protects the small box while keeping large runners fast. Pure and unit-testable; the live
//  sysctl reads live in `SystemInfo`.
//
//  `resolution(…)` carries the INPUTS beside the answer so the machine shape can be printed on every
//  run (TC-69): a hosted VM label like `mac_mini_m2` can hide two different machines, and until the
//  shape was printed it had to be inferred backwards from the resolved xcodebuild flag. `Resolution`
//  is one field of `MachineShape`, which is what both `armador machine` and `armador test` render —
//  `summary` below is the ONE rendering of the worker line.
//

import Foundation

public enum WorkerCap {
    /// The worker cap together with the capacity facts it was computed from — carried by
    /// ``MachineShape`` and printed by `armador test` and `armador machine`, so a CI log records the
    /// VM it ran on, not just the resulting flag.
    ///
    /// > Note: `workers == nil` means "no `-maximum-parallel-testing-workers` flag": either
    /// > xcodebuild auto-sizes (an override of `0`/empty/unparseable) or no cap applies at all
    /// > (``notApplicableReason``).
    public struct Resolution: Sendable, Codable, Equatable {
        /// Performance cores reported by the host (`SystemInfo.performanceCores`).
        public let performanceCores: Int
        /// Physical memory reported by the host, rounded down to whole gigabytes.
        public let physicalMemoryGB: Int
        /// The raw `TEST_MAX_WORKERS` value, or `nil` when unset.
        public let override: String?
        /// CPU bound: performance cores clamped to `1…8`.
        public let cpuCap: Int
        /// Memory bound: `(RAM_GB − 2) / 3`, floored at 2.
        public let memoryCap: Int
        /// The resolved worker count, or `nil` when no `-maximum-parallel-testing-workers` is passed.
        public let workers: Int?
        /// Why no cap applies (native macOS runs in-process, `--no-parallel` runs on the device),
        /// or `nil` when the cap was computed.
        public let notApplicableReason: String?

        /// One log line carrying both the answer and its inputs, e.g.
        /// `workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)`.
        public var summary: String {
            let shape = "perf cores \(performanceCores)"
            let ram = "RAM \(physicalMemoryGB) GB"
            if let notApplicableReason {
                return "workers=n/a (\(shape), \(ram) — \(notApplicableReason))"
            }
            let resolved = workers.map(String.init) ?? "auto"
            return "workers=\(resolved) (\(shape) → cap \(cpuCap), \(ram) → cap \(memoryCap), "
                + "override \(override.map { $0.isEmpty ? "empty" : $0 } ?? "none"))"
        }

        init(performanceCores: Int,
             physicalMemoryGB: Int,
             override: String?,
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

    private static let bytesPerGB: Int64 = 1_073_741_824

    /// Resolve the worker count. `override` is the raw `TEST_MAX_WORKERS` value: unset → dynamic
    /// sizing; `"0"`/empty/unparseable → `nil` (let xcodebuild auto-size); a number → that number.
    public static func resolve(override: String?, performanceCores: Int, memoryBytes: Int64) -> Int? {
        resolution(override: override, performanceCores: performanceCores, memoryBytes: memoryBytes).workers
    }

    /// Resolve the worker count *and* the inputs it came from, for the one machine-shape line
    /// `armador test` prints before every xcodebuild invocation.
    public static func resolution(override: String?,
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
            Int(override).flatMap { $0 > 0 ? $0 : nil }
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
