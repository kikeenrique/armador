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
    /// `--no-parallel` as typed, or implied by a platform that never runs on clones (watchOS).
    var runsDirect: Bool {
        noParallel || TestDeviceBootPolicy.runsDirectOnly(platform)
    }

    /// The tuning options this command line typed (`TestTuningOptions.typed`).
    var typedTuningOptions: TestTuningOptions {
        TestTuningOptions.typed(simulator: platform != .macOS,
                                maxWorkers: maxWorkers,
                                noParallel: runsDirect,
                                defaultAllowance: defaultAllowance,
                                maxAllowance: maxAllowance)
    }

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
        let requestsParallel = platform != .macOS && !runsDirect && !planDecides
        let resolvedCap = resolveWorkerCap(parallel: requestsParallel, planDecides: planDecides)
        let capOfOne = requestsParallel && WorkerCap.runsDirectOnDevice(workers: resolvedCap.workers)
        let shape = MachineShape.current(environment: environment,
                                         workerCap: capOfOne ? WorkerCap.directOnDevice(resolvedCap) : resolvedCap)
        return (requestsParallel && !capOfOne, shape)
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
            } else if TestDeviceBootPolicy.runsDirectOnly(platform) {
                "watchOS, direct on the paired watch (a clone is not paired)"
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

    /// How the run uses its device: a run that does not leave parallelism to the plan is direct (an
    /// explicit clone run is never pre-booted), and one that does is decided by `planFile`, the plan
    /// the run names as read before the run (``forwardedPlanFile(root:)``).
    func deviceUse(typedOptions: TestTuningOptions, planFile: TestPlanFile?) -> TestDeviceBootPolicy.DeviceUse {
        TestDeviceBootPolicy.use(platform: platform,
                                 planDecides: TestTuningOptions.planDecidesParallelism(arguments: xcodebuildArguments,
                                                                                       typed: typedOptions),
                                 plan: planFile)
    }

    /// Boots the device before xcodebuild does, when the run pre-boots: xcodebuild shuts down a device it
    /// booted itself, which leaves `SIGTERM_TIMEOUT` crash reports, and leaves running one it found
    /// booted (``TestDeviceBootPolicy``). A run whose plan tests on clones boots none, since xcodebuild
    /// may shut the source down to clone it, and says so on its `▶ device:` line.
    func prepareDevice(udid: String?,
                       requestsClones: Bool,
                       use: TestDeviceBootPolicy.DeviceUse,
                       environment: [String: String],
                       developerDirectory: DeveloperDirectory) async throws {
        if TestDeviceBootPolicy.preBoots(platform: platform, requestsClones: requestsClones, use: use), let udid {
            try await preBootDevice(udid: udid, use: use, environment: environment, developerDirectory: developerDirectory)
        } else if use == .planOnClones {
            ArmadorLog.diagnostics.info("\(TestDeviceBootPolicy.notBootedLine)")
        }
    }

    /// Boots the run's device through the bounded `SimulatorBoot` and says whether it was already
    /// booted. A failure is fatal: nothing has started, so there is no summary to write. The device is
    /// never shut down afterwards.
    ///
    /// A watch run boots its companion phone first (``TestDeviceBootPolicy/bootOrder(platform:)``) and
    /// leaves both running.
    func preBootDevice(udid: String,
                       use: TestDeviceBootPolicy.DeviceUse,
                       environment: [String: String],
                       developerDirectory: DeveloperDirectory) async throws {
        for device in TestDeviceBootPolicy.bootOrder(platform: platform) {
            switch device {
            case .companionPhone:
                let phone = try await SimulatorEnsure.companion(environment: environment)
                let outcome = try await SimulatorBoot.bootAndWait(udid: phone.udid,
                                                                  target: phone.target,
                                                                  developerDirectory: developerDirectory)
                // Only a watch run boots a companion phone, and a watch run is always direct.
                let state = TestDeviceBootPolicy.bootState(outcome, use: .direct)
                ArmadorLog.diagnostics.info("▶ companion phone: \(state) — \(phone.target.device), \(phone.source.summary)")
            case .destination:
                let target = try SimulatorList.target(for: platform, environment: environment)
                let outcome = try await SimulatorBoot.bootAndWait(udid: udid,
                                                                  target: target,
                                                                  developerDirectory: developerDirectory)
                ArmadorLog.diagnostics.info("\(TestDeviceBootPolicy.deviceLine(outcome, use: use))")
            }
        }
    }
}
