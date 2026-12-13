//
//  SimRestartCoreCommand.swift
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

/// `armador sim-restart-core` — shuts down every device and stops CoreSimulatorService, the owner's
/// hand-run reset against RealityKit drawable starvation, whose state is thought to live on the host,
/// where `simctl erase` does not reach. It is in no lane (specs/build-and-commands.md § Tests).
///
/// It takes no platform, because one CoreSimulator world serves every runtime, and quits no GUI. Every
/// step tolerates "nothing to stop", so it is idempotent.
struct SimRestartCoreCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-restart-core",
        abstract: "Restart the host CoreSimulator world (shutdown all + stop the service; quits no GUI)."
    )

    @Option(name: .customLong("settle"),
            help: "Seconds to wait after the last step, before the next simctl call respawns the service.")
    var settle: Double = 3

    func run() async throws {
        // `simctl shutdown all` shuts down the devices of whichever Xcode issues it, so it runs under the
        // pinned one.
        _ = try ToolchainEnvironment.resolve()
        ArmadorLog.diagnostics.warning("\(SimulatorShutdownWarning.line(command: "sim-restart-core"))")
        let plan = SimulatorHostResetPlan(settleSeconds: settle)
        for step in plan.steps {
            do {
                try await Shell.run(step.executable, step.arguments, echo: false)
                ArmadorLog.output.info("✓ \(step.executable) \(step.arguments.joined(separator: " ")) — \(step.purpose)")
            } catch {
                guard step.tolerateFailure else {
                    throw error
                }
                ArmadorLog.output
                    .info("· \(step.executable) \(step.arguments.joined(separator: " ")) — nothing to stop (tolerated)")
            }
        }
        if plan.settleSeconds > 0 {
            try await Task.sleep(for: .seconds(plan.settleSeconds))
        }
        ArmadorLog.output.info("✓ CoreSimulator world restarted (next simctl call respawns the service)")
    }
}
