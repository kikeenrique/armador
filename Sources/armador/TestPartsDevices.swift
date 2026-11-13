//
//  TestPartsDevices.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Erases and boots the simulators of `armador test-parts`, each resolved from a run's `--device`
/// exactly as `armador test` resolves it, by the pinned Xcode's `simctl`.
struct TestPartsDevices: Sendable {
    /// The pinned Xcode, whose CoreSimulator world the devices belong to.
    let developerDirectory: DeveloperDirectory
    /// The toolchain environment (mise.toml `[env]` plus the pinned Xcode), before any `--device`.
    let toolchainEnvironment: [String: String]

    /// Prepares each part's device for its first run, one device after another so no two boot at once;
    /// every run's own pre-boot then finds its device booted. A device that cannot be prepared (not
    /// created on a host without its model's runtime, a boot that does not finish) fails only its own part,
    /// so the other parts still run and give their verdicts.
    ///
    /// - Returns: The names of the parts whose device was not prepared.
    func prepareFirstRuns(of parts: [TestPart]) async -> Set<String> {
        var unprepared: Set<String> = []
        for part in parts {
            guard let first = part.runs.first else {
                continue
            }
            do {
                try await prepare(for: first)
            } catch {
                ArmadorLog.diagnostics.error("❌ part \(part.name): device not prepared for \(first.runLabel) — \(error)")
                unprepared.insert(part.name)
            }
        }
        return unprepared
    }

    /// Erases the run's device when the run asks, then boots it, and prints the `✓ sim ready` line.
    func prepare(for run: TestPartRun) async throws {
        guard let device = run.testDevice else {
            throw ValidationError("run \(run.runLabel): '\(run.device)' is not a device")
        }
        let environment = try device.applied(to: toolchainEnvironment)
        if run.erase {
            try await SimulatorErase.erase(platform: .iOS, environment: environment)
        }
        let udid = try await AppRunFlow.bootSimulator(platform: .iOS,
                                                      environment: environment,
                                                      developerDirectory: developerDirectory)
        ArmadorLog.output.info("✓ sim ready for \(run.runLabel): \(udid)")
    }
}
