//
//  TestCommand+Parallelism.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  How `armador test` decides whether a run asks xcodebuild for clones, the machine shape it prints,
//  and the pre-boot of a device the run tests on directly. Split out of `TestCommand.swift` (SwiftLint's
//  body limits); the members are internal rather than private only because they live in this file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// Whether this run asks for parallel clones, and the machine shape to print for it.
    ///
    /// One machine-shape line per run, every platform (TC-69): a hosted VM label can hide two different
    /// machines, and the resolved cap is the cheapest proof of which one this is. Native macOS runs
    /// in-process, so it prints the shape and says the cap does not apply. The full report is
    /// `armador machine` (a CI preamble step); this line renders from the SAME `MachineShape`.
    ///
    /// A cap that resolves to exactly ONE worker runs DIRECT on the device, not on a clone (TC-74):
    /// `-parallel-testing-enabled YES -maximum-parallel-testing-workers 1` runs the same tests serially
    /// anyway, so the clone buys nothing — and it is the clone that costs. Creating one makes the lane
    /// wait for a fresh device to become ready, which under host load is the stall the (since removed)
    /// inactivity watchdog's build arm used to kill as a hang (TC-73: the killed clone's
    /// `MobileInstallation` log was EMPTY; on an idle host the same path takes 3 s). It also costs the
    /// live output stream, because the clone buffers every test line to the end of the session.
    /// `--max-workers=0` (auto-size) and 2+ still get clones — and boot them in seconds.
    ///
    /// A `-testPlan` run with no typed `--max-workers` / `--no-parallel` asks for nothing: the plan's
    /// per-target "Execute in parallel" decides (owner decision, 2026-09-30), so no cap is resolved.
    ///
    /// - Parameters:
    ///   - typedOptions: The tuning options the caller typed (`TestTuningOptions.typed`).
    ///   - environment: The toolchain environment the machine shape is read under.
    /// - Returns: Whether the invocation asks for clones, and the shape the `▶ machine:` line renders.
    func resolveParallelism(typedOptions: TestTuningOptions,
                            environment: [String: String]) -> (parallel: Bool, shape: MachineShape) {
        let planDecides = TestTuningOptions.planDecidesParallelism(arguments: xcodebuildArguments,
                                                                   typed: typedOptions)
        let requestsParallel = platform != .macOS && !noParallel && !planDecides
        let resolvedCap = resolveWorkerCap(parallel: requestsParallel, planDecides: planDecides)
        let runsDirect = requestsParallel && WorkerCap.runsDirectOnDevice(workers: resolvedCap.workers)
        let shape = MachineShape.current(environment: environment,
                                         workerCap: runsDirect ? WorkerCap.directOnDevice(resolvedCap) : resolvedCap)
        return (requestsParallel && !runsDirect, shape)
    }

    /// The cap plus the machine shape it came from. Native macOS tests run in-process — no simulator
    /// clones, so no parallel flags or worker cap; `--no-parallel` opts a simulator suite out of
    /// clones too (visionOS XCUITest — see the flag), and a `-testPlan` run leaves the choice to the
    /// plan. All of them still report the machine.
    ///
    /// A fourth route to a run with no clones is decided by the CALLER of this method rather than
    /// here, because it needs the resolved number: a cap of exactly one worker (TC-74). This method
    /// still resolves it normally so the bounds that produced the `1` stay in the banner.
    func resolveWorkerCap(parallel: Bool, planDecides: Bool) -> WorkerCap.Resolution {
        guard parallel else {
            let reason = if platform == .macOS {
                "native macOS, in-process"
            } else if planDecides {
                "the test plan decides parallelism (no --max-workers)"
            } else {
                "--no-parallel, direct on device"
            }
            return WorkerCap.notApplicable(reason: reason,
                                           performanceCores: SystemInfo.performanceCores,
                                           memoryBytes: SystemInfo.memoryBytes)
        }
        return WorkerCap.resolution(override: maxWorkers,
                                    performanceCores: SystemInfo.performanceCores,
                                    memoryBytes: SystemInfo.memoryBytes)
    }

    /// Boot the run's device through the one bounded boot (`SimulatorBoot`, TC-114) and say in the run
    /// header whether this run booted it or found it booted. A boot failure throws, which is fatal for
    /// the run — nothing has been started yet, so there is no summary to write. The device is never
    /// shut down afterwards.
    func preBootDevice(udid: String,
                       environment: [String: String],
                       developerDirectory: DeveloperDirectory) async throws {
        let target = try SimulatorList.target(for: platform, environment: environment)
        let outcome = try await SimulatorBoot.bootAndWait(udid: udid, target: target, developerDirectory: developerDirectory)
        let state = outcome == .alreadyBooted ? "was already booted" : "booted before the run"
        ArmadorLog.diagnostics.info("▶ device: \(state) (\(TestDeviceBootPolicy.reason))")
    }
}
