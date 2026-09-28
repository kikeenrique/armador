//
//  SimRestartCoreCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador sim-restart-core [--settle <seconds>]` — restart the HOST-side simulator world (shutdown all
//  → terminate CoreSimulatorService) so the RealityKit UI pass starts against a fresh render server.
//  COMPLEMENTS `sim-erase`, it does not replace it: erase clears the DEVICE image (app/TCC state), this
//  restarts the host service on the theory that the drawable-starvation state of TC-34 accumulates there —
//  measured, `simctl erase` leaves a stalled surface stalled (gotchas § "Orbit is dead" … DRAWABLE STALL);
//  that this restart HELPS has never been measured, and the documentary check that would have settled it
//  found nothing to check (2026-09-20: only ~7 days of `backboardd*.ips` are retained, every dated TC-34
//  stall is from August). So NO lane runs it any more — not a CI step on either service, not a mise task.
//  Run it BY HAND before a 3D run you intend to trust; putting it back in a lane needs a measurement.
//
//  It quits NO GUI (2026-09-20): armador opens no simulator host GUI, so it has none of its own to close,
//  and a human's open Simulator.app or Device Hub is not its business. It also cannot fix a host
//  `coreaudiod` wedge — that daemon lives outside the simulator world.
//
//  Takes no platform argument, unlike sim-erase/sim-prep: there is ONE CoreSimulator world per host, shared
//  by every runtime, so a per-platform form would be a lie about what it resets. Run it BEFORE sim-erase —
//  the service respawns automatically on the next `simctl` call, so the erase that follows brings the world
//  back up on its own.
//
//  Idempotent by construction: every step tolerates a non-zero exit ("no matching processes" is the
//  success case), so a second run, or a first run on a host with nothing booted, exits 0.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct SimRestartCoreCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "sim-restart-core",
        abstract: "Restart the host CoreSimulator world (shutdown all + stop the service; quits no GUI)."
    )

    @Option(name: .customLong("settle"),
            help: "Seconds to wait after the last step, before the next simctl call respawns the service.")
    var settle: Double = 3

    func run() throws {
        // CoreSimulatorService is host-wide, but the `xcrun simctl shutdown all` that precedes the
        // kills is not: it shuts down the devices of whichever Xcode issues it. The branch's pin is
        // read here too, so the world that comes back up is the world the suite boots into.
        _ = try ToolchainEnvironment.resolve()
        let plan = SimulatorHostResetPlan(settleSeconds: settle)
        for step in plan.steps {
            let result = Result {
                try Shell.run(step.executable, step.arguments, echo: false)
            }
            switch result {
            case .success:
                ArmadorLog.output.info("✓ \(step.executable) \(step.arguments.joined(separator: " ")) — \(step.purpose)")
            case let .failure(error):
                guard step.tolerateFailure else {
                    throw error
                }
                ArmadorLog.output
                    .info("· \(step.executable) \(step.arguments.joined(separator: " ")) — nothing to stop (tolerated)")
            }
        }
        if plan.settleSeconds > 0 {
            Thread.sleep(forTimeInterval: plan.settleSeconds)
        }
        ArmadorLog.output.info("✓ CoreSimulator world restarted (next simctl call respawns the service)")
    }
}
