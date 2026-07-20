//
//  WorkerCapTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("WorkerCap")
struct WorkerCapTests {
    private let gb: Int64 = 1_073_741_824

    @Test("explicit TEST_MAX_WORKERS wins")
    func explicitOverride() {
        #expect(WorkerCap.resolve(override: "5", performanceCores: 2, memoryBytes: 8 * gb) == 5)
    }

    @Test("TEST_MAX_WORKERS=0 or empty lets xcodebuild auto-size")
    func autoSize() {
        #expect(WorkerCap.resolve(override: "0", performanceCores: 8, memoryBytes: 32 * gb) == nil)
        #expect(WorkerCap.resolve(override: "", performanceCores: 8, memoryBytes: 32 * gb) == nil)
    }

    @Test("CPU-bound box: perf cores capped at 8")
    func cpuBound() {
        // 64 GB → memCap 20; 10 perf cores → cpuCap 8 (hard cap) → tighter is 8.
        #expect(WorkerCap.resolve(override: nil, performanceCores: 10, memoryBytes: 64 * gb) == 8)
    }

    @Test("memory-bound box: ~3 GB per worker after a 2 GB host reserve")
    func memoryBound() {
        // 16 GB → (16-2)/3 = 4; 8 perf cores → cpuCap 8 → tighter is 4.
        #expect(WorkerCap.resolve(override: nil, performanceCores: 8, memoryBytes: 16 * gb) == 4)
    }

    @Test("small box is floored at 2, never throttled to serial by the memory bound")
    func smallBoxFloor() {
        // 8 GB → (8-2)/3 = 2 (the Codemagic M2 mini case).
        #expect(WorkerCap.resolve(override: nil, performanceCores: 4, memoryBytes: 8 * gb) == 2)
    }

    @Test("a failed memory read (0 bytes) falls back to the floor of 2")
    func failedMemoryRead() {
        #expect(WorkerCap.resolve(override: nil, performanceCores: 4, memoryBytes: 0) == 2)
    }
}
