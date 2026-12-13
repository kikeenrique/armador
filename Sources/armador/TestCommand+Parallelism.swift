//
//  TestCommand+Parallelism.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  Whether a run asks xcodebuild for clones, the machine shape it prints, and the pre-boot of a device
//  tested on directly. Internal rather than private only because they live in their own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// Whether this run asks for parallel clones, and the machine shape to print for it.
    ///
    /// Every run prints the shape, because a hosted VM label can hide two different machines; it is the
    /// same `MachineShape` `armador machine` reports in full.
    ///
    /// A cap of exactly one worker runs direct on the device: one clone runs the same tests serially
    /// anyway, waits for a fresh device to become ready (slow under host load), and buffers every test
    /// line to the end of the session. A `-testPlan` run with no typed `--max-workers` /
    /// `--no-parallel` leaves parallelism to the plan, so no cap is resolved.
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

    /// The cap plus the machine shape it came from, or a not-applicable reason for native macOS,
    /// `--no-parallel` and a plan-decided run.
    ///
    /// A cap of one is resolved normally and turned into a direct run by the caller, so the bounds that
    /// produced the `1` stay in the banner.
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

    /// Boots the run's device through the bounded `SimulatorBoot` and says whether it was already
    /// booted. A failure is fatal: nothing has started, so there is no summary to write. The device is
    /// never shut down afterwards.
    func preBootDevice(udid: String,
                       environment: [String: String],
                       developerDirectory: DeveloperDirectory) async throws {
        let target = try SimulatorList.target(for: platform, environment: environment)
        let outcome = try await SimulatorBoot.bootAndWait(udid: udid, target: target, developerDirectory: developerDirectory)
        let state = outcome == .alreadyBooted ? "was already booted" : "booted before the run"
        ArmadorLog.diagnostics.info("▶ device: \(state) (\(TestDeviceBootPolicy.reason))")
    }
}
