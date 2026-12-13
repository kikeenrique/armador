//
//  WorkerCapTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("WorkerCap")
struct WorkerCapTests {
    private let gb: Int64 = 1_073_741_824

    @Test("an explicit --max-workers wins")
    func explicitOverride() {
        // Given/When/Then: an override of 5 on a 2-core box resolves to 5.
        #expect(WorkerCap.resolve(override: 5, performanceCores: 2, memoryBytes: 8 * gb) == 5)
    }

    @Test("--max-workers 0 (or less) lets xcodebuild auto-size")
    func autoSize() {
        // Given/When/Then: an override of 0 or less resolves to no cap, i.e. no
        // `-maximum-parallel-testing-workers` flag at all.
        #expect(WorkerCap.resolve(override: 0, performanceCores: 8, memoryBytes: 32 * gb) == nil)
        #expect(WorkerCap.resolve(override: -1, performanceCores: 8, memoryBytes: 32 * gb) == nil)
    }

    @Test("CPU-bound box: perf cores capped at 8")
    func cpuBound() {
        // Given/When/Then: 64 GB → memCap 20; 10 perf cores → cpuCap 8 (hard cap) → tighter is 8.
        #expect(WorkerCap.resolve(override: nil, performanceCores: 10, memoryBytes: 64 * gb) == 8)
    }

    @Test("memory-bound box: ~3 GB per worker after a 2 GB host reserve")
    func memoryBound() {
        // Given/When/Then: 16 GB → (16-2)/3 = 4; 8 perf cores → cpuCap 8 → tighter is 4.
        #expect(WorkerCap.resolve(override: nil, performanceCores: 8, memoryBytes: 16 * gb) == 4)
    }

    @Test("small box is floored at 2, never throttled to serial by the memory bound")
    func smallBoxFloor() {
        // Given/When/Then: 8 GB → (8-2)/3 = 2, an 8 GB CI VM's shape.
        #expect(WorkerCap.resolve(override: nil, performanceCores: 4, memoryBytes: 8 * gb) == 2)
    }

    @Test("a failed memory read (0 bytes) falls back to the floor of 2")
    func failedMemoryRead() {
        // Given/When/Then: a memory read of 0 bytes resolves to the floor of 2.
        #expect(WorkerCap.resolve(override: nil, performanceCores: 4, memoryBytes: 0) == 2)
    }

    @Test("the summary names the big Codemagic VM's shape and its cap")
    func summaryForLargeCodemagicShape() {
        // Given: the larger of two VMs behind one `mac_mini_m2` label — 4 performance cores, 16 GB.
        // When: the cap is resolved with no --max-workers.
        let resolution = WorkerCap.resolution(override: nil, performanceCores: 4, memoryBytes: 16 * gb)

        // Then: memory allows (16-2)/3 = 4, CPU allows 4, so 4 workers — and the line says both.
        #expect(resolution.workers == 4)
        #expect(resolution.summary == "workers=4 (perf cores 4 → cap 4, RAM 16 GB → cap 4, override none)")
    }

    @Test("the summary names the small Codemagic VM's shape and its cap")
    func summaryForSmallCodemagicShape() {
        // Given: the smaller VM behind the same label — same 4 cores, half the RAM.
        // When: the cap is resolved with no --max-workers.
        let resolution = WorkerCap.resolution(override: nil, performanceCores: 4, memoryBytes: 8 * gb)

        // Then: the memory bound (8-2)/3 = 2 is tighter than the CPU bound of 4, and the line shows
        // both, so the shape is read off the log rather than inferred from the xcodebuild flag.
        #expect(resolution.workers == 2)
        #expect(resolution.summary == "workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)")
    }

    @Test("the summary reports an explicit --max-workers beside the bounds it overrode")
    func summaryForOverride() {
        // Given/When: --max-workers 5 on a box whose own bounds would have said 2.
        let resolution = WorkerCap.resolution(override: 5, performanceCores: 2, memoryBytes: 8 * gb)

        // Then: the override wins, and the line still records what the machine would have allowed.
        #expect(resolution.workers == 5)
        #expect(resolution.summary == "workers=5 (perf cores 2 → cap 2, RAM 8 GB → cap 2, override 5)")
    }

    @Test("the summary reports an auto-sizing override as workers=auto")
    func summaryForAutoSizingOverride() {
        // Given/When: --max-workers 0 — no flag is passed and xcodebuild auto-sizes.
        let resolution = WorkerCap.resolution(override: 0, performanceCores: 8, memoryBytes: 32 * gb)

        // Then: no worker count, and the line says which override produced that.
        #expect(resolution.workers == nil)
        #expect(resolution.summary == "workers=auto (perf cores 8 → cap 8, RAM 32 GB → cap 10, override 0)")
    }

    @Test("the summary shows the memory floor of 2 on a tiny box")
    func summaryForFloor() {
        // Given/When: 4 GB — (4-2)/3 = 0, which the floor lifts to 2.
        let resolution = WorkerCap.resolution(override: nil, performanceCores: 1, memoryBytes: 4 * gb)

        // Then: the CPU bound of 1 is the tighter one, and the floored memory cap is still visible.
        #expect(resolution.workers == 1)
        #expect(resolution.summary == "workers=1 (perf cores 1 → cap 1, RAM 4 GB → cap 2, override none)")
    }

    // MARK: - One worker is not a parallel run

    @Test("exactly one worker runs direct on the device; every other cap keeps its clones")
    func oneWorkerRunsDirect() {
        // Given/When/Then: 1 clone runs the same tests serially as no clone, and only the clone
        // buffers the session's output to the end — so 1 drops the parallel flags and nothing else does.
        #expect(WorkerCap.runsDirectOnDevice(workers: 1))
        #expect(!WorkerCap.runsDirectOnDevice(workers: 2))
        #expect(!WorkerCap.runsDirectOnDevice(workers: 8))
        // `nil` is `--max-workers=0`: xcodebuild auto-sizes, which is a parallel run by request.
        #expect(!WorkerCap.runsDirectOnDevice(workers: nil))
    }

    @Test("a lane's own --max-workers=1 resolves to one worker, which is the direct-on-device shape")
    func serialLaneOverrideResolvesToOne() {
        // Given/When: `--max-workers=1` resolved on a roomy host.
        let resolution = WorkerCap.resolution(override: 1, performanceCores: 12, memoryBytes: 36 * gb)

        // Then: one worker, so the run drops the clone.
        #expect(resolution.workers == 1)
        #expect(WorkerCap.runsDirectOnDevice(workers: resolution.workers))
    }

    @Test("the direct-on-device rendering keeps the bounds that produced the 1, beside the reason")
    func summaryForDirectOnDevice() {
        // Given: a serial run on a 12-core, 36 GB host with `--max-workers=1`.
        let resolved = WorkerCap.resolution(override: 1, performanceCores: 12, memoryBytes: 36 * gb)

        // When: the run is re-rendered as the direct-on-device one it will actually be.
        let direct = WorkerCap.directOnDevice(resolved)

        // Then: no worker flag, and the banner says WHICH mode ran and why — the capacity bounds stay
        // because they are what explains the mode (a `--no-parallel` run has no bounds to show).
        #expect(direct.workers == nil)
        #expect(direct.summary == "workers=n/a (perf cores 12 → cap 8, RAM 36 GB → cap 11, override 1 "
            + "— resolved cap 1, direct on device)")
    }

    @Test("a run with no cap still reports the machine shape")
    func summaryForNotApplicable() {
        // Given/When: a native macOS run — in-process, so no worker cap applies at all.
        let resolution = WorkerCap.notApplicable(reason: "native macOS, in-process",
                                                 performanceCores: 10,
                                                 memoryBytes: 32 * gb)

        // Then: no workers, but the CI log still carries the VM's cores and RAM.
        #expect(resolution.workers == nil)
        #expect(resolution.summary == "workers=n/a (perf cores 10, RAM 32 GB — native macOS, in-process)")
    }
}
