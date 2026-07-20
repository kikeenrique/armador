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

import Foundation

public enum WorkerCap {
    /// Resolve the worker count. `override` is the raw `TEST_MAX_WORKERS` value: unset → dynamic
    /// sizing; `"0"`/empty/unparseable → `nil` (let xcodebuild auto-size); a number → that number.
    public static func resolve(override: String?, performanceCores: Int, memoryBytes: Int64) -> Int? {
        if let override {
            guard let explicit = Int(override), explicit > 0 else {
                return nil
            }
            return explicit
        }

        // CPU bound: performance cores (a failed read falls back to 4 in SystemInfo), hard cap 8.
        let cpuCap = min(max(performanceCores, 1), 8)

        // Memory bound: ~3 GB per worker, reserving 2 GB for the host (xcodebuild + CoreSimulator +
        // OS). Floored at 2 so a normal CI box is never throttled to serial, and so a failed read
        // (memoryBytes = 0) falls back to a safe 2 rather than 0.
        let memoryGB = Int(memoryBytes / 1_073_741_824)
        let usableGB = memoryGB > 2 ? memoryGB - 2 : memoryGB
        let memCap = max(usableGB / 3, 2)

        return max(min(cpuCap, memCap), 1)
    }
}
