//
//  TestPartsDevices.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// Boots and cleans the simulators of `armador test-parts`, each resolved from a run's `--device`
/// exactly as `armador test` resolves it, by the pinned Xcode's `simctl`.
struct TestPartsDevices: Sendable {
    /// The pinned Xcode, whose CoreSimulator world the devices belong to.
    let developerDirectory: DeveloperDirectory
    /// The toolchain environment (mise.toml `[env]` plus the pinned Xcode), before any `--device`.
    let toolchainEnvironment: [String: String]
    /// What the parts file's scheme installs (app first, then its extensions), reset by `erase: true`.
    let bundleIdentifiers: [String]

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

    /// Boots the run's device, resets the scheme's apps on it in place when the run says `erase: true`
    /// (or shuts it down and erases it first for `erase: "device"`), and prints the `✓ sim ready` line.
    func prepare(for run: TestPartRun) async throws {
        guard let device = run.testDevice else {
            throw ValidationError("run \(run.runLabel): '\(run.device)' is not a device")
        }
        let environment = try device.applied(to: toolchainEnvironment)
        if run.erase == .device {
            ArmadorLog.diagnostics.warning("""
            ⚠︎ \(run.runLabel): erase "device" shuts the simulator down and erases it; on a Mac whose crash \
            reporter shows dialogs for background processes, each stopped service can raise one
            """)
            try await SimulatorErase.erase(platform: .iOS, environment: environment)
        }
        let udid = try await AppRunFlow.bootSimulator(platform: .iOS,
                                                      environment: environment,
                                                      developerDirectory: developerDirectory)
        if run.erase == .app {
            try await resetApps(on: udid, environment: environment, runLabel: run.runLabel)
        }
        ArmadorLog.output.info("✓ sim ready for \(run.runLabel): \(udid)")
    }

    /// Runs ``SimulatorAppResetPlan`` on the booted device, under the pinned Xcode's `simctl`.
    private func resetApps(on udid: String, environment: [String: String], runLabel: String) async throws {
        if bundleIdentifiers.isEmpty {
            ArmadorLog.diagnostics.warning("⚠︎ \(runLabel): the scheme installs no app, so only the keychain is reset")
        }
        let plan = SimulatorAppResetPlan(udid: udid, bundleIdentifiers: bundleIdentifiers)
        for step in plan.steps {
            do {
                try await Shell.run(step.executable, step.arguments, environment: environment, echo: false, stream: false)
            } catch {
                guard step.tolerateFailure else {
                    throw error
                }
            }
        }
        let apps = bundleIdentifiers.isEmpty ? "" : " (\(bundleIdentifiers.joined(separator: ", ")))"
        ArmadorLog.output.info("✓ reset in place for \(runLabel): app, privacy grants, keychain\(apps)")
    }
}
