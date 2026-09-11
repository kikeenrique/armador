//
//  MachineShapeTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("MachineShape")
struct MachineShapeTests {
    private static let gb: Int64 = 1_073_741_824

    /// The shape of one host, with the worker cap resolved from the same cores/RAM — the only way to
    /// build a `MachineShape` for a machine this process is not running on.
    private static func shape(model: String,
                              chip: String,
                              totalCores: Int,
                              performanceCores: Int,
                              memoryGB: Int,
                              override: Int? = nil,
                              operatingSystemVersion: String = "26.0.1",
                              developerDirectory: String? = nil) -> MachineShape {
        MachineShape(model: model,
                     chip: chip,
                     totalCores: totalCores,
                     performanceCores: performanceCores,
                     physicalMemoryGB: memoryGB,
                     operatingSystemVersion: operatingSystemVersion,
                     developerDirectory: developerDirectory,
                     workerCap: WorkerCap.resolution(override: override,
                                                     performanceCores: performanceCores,
                                                     memoryBytes: Int64(memoryGB) * gb))
    }

    @Test("the human report names the big Codemagic VM's facts, aligned")
    func humanReportForLargeCodemagicShape() {
        // Given: the fast `mac_mini_m2` of 2026-09-08 — 4 performance cores, 16 GB, no override.
        let shape = Self.shape(model: "Macmini14,12",
                               chip: "Apple M2",
                               totalCores: 8,
                               performanceCores: 4,
                               memoryGB: 16)

        // When: the host-facing report is rendered.
        let lines = shape.humanReadable.components(separatedBy: "\n")

        // Then: one aligned `key: value` line per fact, ending in the worker cap and its inputs.
        #expect(lines == [
            "model:         Macmini14,12",
            "chip:          Apple M2",
            "cores:         8 (4 performance)",
            "memory:        16 GB",
            "macOS:         26.0.1",
            "DEVELOPER_DIR: not set (Xcode not probed — `xcode-select -p` is a shell-out)",
            "--max-workers: none",
            "worker cap:    workers=4 (perf cores 4 → cap 4, RAM 16 GB → cap 4, override none)"
        ], "every fact gets its own line and the values line up")
    }

    @Test("the human report separates the small Codemagic VM from the big one")
    func humanReportForSmallCodemagicShape() {
        // Given: the slow `mac_mini_m2` of the same day — same label, same cores, half the RAM.
        let shape = Self.shape(model: "Macmini14,12",
                               chip: "Apple M2",
                               totalCores: 8,
                               performanceCores: 4,
                               memoryGB: 8)

        // When/Then: the report shows the 8 GB and the memory-bound cap of 2 that follows from it —
        // the 4→2 split that had to be inferred backwards from the xcodebuild flag before TC-69.
        #expect(shape.humanReadable.contains("memory:        8 GB"))
        #expect(shape.workerCap.workers == 2)
        #expect(shape.humanReadable.contains(
            "worker cap:    workers=2 (perf cores 4 → cap 4, RAM 8 GB → cap 2, override none)"
        ))
    }

    @Test("the local shape reports its override and DEVELOPER_DIR verbatim")
    func humanReportForLocalShape() {
        // Given: a local dev box run with `--max-workers 6`, and DEVELOPER_DIR set.
        let shape = Self.shape(model: "Mac16,10",
                               chip: "Apple M4 Pro",
                               totalCores: 14,
                               performanceCores: 10,
                               memoryGB: 24,
                               override: 6,
                               developerDirectory: "/Applications/Xcode.app/Contents/Developer")

        // When: the report is rendered.
        let report = shape.humanReadable

        // Then: the toolchain path is echoed (never resolved by a shell-out) and the override is
        // shown beside the bounds it overrode, named by the OPTION that carried it — the
        // `TEST_MAX_WORKERS` row this replaced was retired on 2026-09-10.
        #expect(report.contains("DEVELOPER_DIR: /Applications/Xcode.app/Contents/Developer"))
        #expect(report.contains("--max-workers: 6"))
        #expect(report.contains("worker cap:    workers=6 (perf cores 10 → cap 8, RAM 24 GB → cap 7, override 6)"))
    }

    @Test("the JSON report round-trips every fact")
    func jsonRoundTrip() throws {
        // Given: a shape carrying every optional in its non-nil form.
        let shape = Self.shape(model: "Mac16,10",
                               chip: "Apple M4 Pro",
                               totalCores: 14,
                               performanceCores: 10,
                               memoryGB: 24,
                               override: 6,
                               developerDirectory: "/Applications/Xcode.app/Contents/Developer")

        // When: it is encoded and decoded again.
        let json = try shape.jsonReport()
        let decoded = try JSONDecoder().decode(MachineShape.self, from: Data(json.utf8))

        // Then: nothing is lost — the CI log's JSON is the shape a correlation script reads back.
        #expect(decoded == shape)
        #expect(json.contains("\"physicalMemoryGB\" : 24"), "the JSON carries the facts under stable keys")
        #expect(json.contains("\"workerCap\""), "the cap and its inputs ride along, not just the answer")
    }

    @Test("the JSON report omits an unset DEVELOPER_DIR rather than inventing one")
    func jsonOmitsUnsetDeveloperDirectory() throws {
        // Given/When: a host with no DEVELOPER_DIR in the environment.
        let json = try Self.shape(model: "Macmini14,12",
                                  chip: "Apple M2",
                                  totalCores: 8,
                                  performanceCores: 4,
                                  memoryGB: 8)
            .jsonReport()

        // Then: the key is absent (a nil optional), so nothing reads as a resolved Xcode path.
        #expect(!json.contains("developerDirectory"))
    }

    @Test("the test-run line is the machine command's one-line rendering, not a second one")
    func runLineMatchesTheMachineCommand() {
        // Given: the 8 GB Codemagic shape.
        let shape = Self.shape(model: "Macmini14,12",
                               chip: "Apple M2",
                               totalCores: 8,
                               performanceCores: 4,
                               memoryGB: 8)

        // When/Then: `armador test`'s `▶ machine:` line and the report's `worker cap` value are the
        // same string from the same code path — the two can never drift apart.
        #expect(shape.workerSummary == shape.workerCap.summary)
        #expect(shape.humanReadable.hasSuffix("worker cap:    \(shape.workerSummary)"))
    }

    @Test("a run with no worker cap still reports the machine")
    func shapeForRunWithoutACap() {
        // Given: a native macOS run — in-process, so no simulator clones and no cap at all.
        let shape = MachineShape(model: "Mac16,10",
                                 chip: "Apple M4 Pro",
                                 totalCores: 14,
                                 performanceCores: 10,
                                 physicalMemoryGB: 24,
                                 operatingSystemVersion: "26.0.1",
                                 developerDirectory: nil,
                                 workerCap: WorkerCap.notApplicable(reason: "native macOS, in-process",
                                                                    performanceCores: 10,
                                                                    memoryBytes: 24 * Self.gb))

        // When/Then: the cores and RAM still reach the log, with the reason no cap applies.
        #expect(shape.workerSummary == "workers=n/a (perf cores 10, RAM 24 GB — native macOS, in-process)")
        #expect(shape.humanReadable.contains("cores:         14 (10 performance)"))
    }

    @Test("reading this host produces a plausible shape")
    func currentHostShape() {
        // Given/When: the live read — the one part of MachineShape that touches the machine.
        // The cap override arrives as a PARAMETER, never from the environment: `MachineShape.current`
        // reads no `TEST_*` variable since 2026-09-10, so an ambient shell value cannot change what a
        // lane reports it ran under.
        let shape = MachineShape.current(environment: ["TEST_MAX_WORKERS": "9"], maxWorkers: 3)

        // Then: the host answered with real capacity, the injected override reached the cap, and the
        // retired variable in the environment was ignored.
        #expect(shape.totalCores >= shape.performanceCores, "efficiency cores never make the total smaller")
        #expect(shape.performanceCores >= 1)
        #expect(shape.physicalMemoryGB >= 1)
        #expect(shape.workerCap.override == 3)
        #expect(shape.workerCap.workers == 3)
        #expect(!shape.operatingSystemVersion.isEmpty)
    }
}
