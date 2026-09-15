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
//  The override is an `armador test --max-workers <n>` value, NOT an environment variable: the
//  `TEST_MAX_WORKERS` variable this used to read was retired on 2026-09-10 (owner decision — "env vars
//  go always tied to hidden forgettable problems"), so the cap a lane runs under is discoverable in
//  `armador test --help` and readable off its command line instead of depending on what a shell
//  happened to export.
//
//  A cap of exactly ONE is not a parallel run at all, and since TC-74 it is not invoked as one:
//  `directOnDevice(_:)` drops `-parallel-testing-enabled` for it. A single worker on a clone buys no
//  parallelism and costs twice — the lane waits for a freshly created device to become ready (under
//  host load, the TC-73 stall: a clone that should take 3 s never even reached install), and the clone
//  buffers every test line to the end of the session. Same tests, same order, same serial execution —
//  no clone, a live log, and a phase marker the inactivity watchdog can see.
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
        /// clone too (TC-74) — or `nil` when the cap was computed and the flags are passed.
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
    /// therefore run direct on the destination device rather than on a clone (TC-74).
    ///
    /// Deliberately the same shape as the `--no-parallel` reason `armador test` renders for the
    /// visionOS UI lane — the two arrive at the same run mode by different routes, and a log reader
    /// should not have to learn two vocabularies for "no clones were used".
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
    /// instead of on parallel clones — true for exactly one worker (TC-74).
    ///
    /// One worker and no `-parallel-testing-enabled` run the same tests in the same order on the same
    /// machine; what differs is whether a clone is created at all. With the flag, xcodebuild clones the
    /// destination device and must wait for that fresh device to become ready — 3 s on an idle host
    /// (`Boot requested` → `Requesting install` → `Requesting launch` in the CoreSimulator service
    /// log), but unbounded under load, which is the TC-73 stall the build arm was killing as a host
    /// death. The clone also **buffers every test line to the end of the session**: measured on the
    /// green run `34267782696`, all 298 `Test case … passed` lines of the iOS Snapshot and
    /// Accessibility lanes were flushed *after* `** TEST SUCCEEDED **`. Without the flag there is no
    /// clone and the same suites stream live, which is what gives
    /// ``InactivityWatchdogPlan/leavesBuildPhase(_:)`` a line to switch phase on. `0` (auto-size) and
    /// 2+ keep the flags: those genuinely need clones, and boot them in seconds.
    public static func runsDirectOnDevice(workers: Int?) -> Bool {
        workers == 1
    }

    /// Re-render a resolution whose cap came out at exactly `1` as a direct-on-device run: no
    /// `-maximum-parallel-testing-workers`, and a `▶ machine:` line that says which mode ran.
    ///
    /// The capacity inputs and the `--max-workers` override are kept, unlike
    /// ``notApplicable(reason:performanceCores:memoryBytes:)``, because here they are exactly what
    /// explains the mode — a reader needs to see that the box (or the lane's own `--max-workers=1`)
    /// asked for one worker before the run dropped the clone.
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
