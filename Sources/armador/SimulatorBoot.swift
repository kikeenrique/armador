//
//  SimulatorBoot.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

/// The one way armador boots a simulator and waits for it: `simctl boot`, then `simctl bootstatus`,
/// under one deadline, so no caller can wait on a device forever.
///
/// A failure names the UDID and the state `simctl list devices` reports. The decisions are
/// `SimulatorBootPlan`'s (ArmadorCore); specs/build-and-commands.md § Simulator boot and preparation.
enum SimulatorBoot {
    /// Boot `udid` (tolerating only "already booted") and block until it has finished booting, all
    /// inside `SimulatorBootPlan.bootWaitLimit`. Throws `SimulatorBootError` otherwise.
    ///
    /// - Returns: `SimulatorBootOutcome.booted` when this call started the device,
    ///   `SimulatorBootOutcome.alreadyBooted` when `simctl list devices` listed it `Booted` before the
    ///   call (then no `simctl boot` is issued) or the boot refused it as booted; never
    ///   `SimulatorBootOutcome.failed`, which throws instead.
    @discardableResult
    static func bootAndWait(udid: String,
                            target: SimulatorTarget,
                            developerDirectory: DeveloperDirectory) async throws -> SimulatorBootOutcome {
        let toolchain = developerDirectory.environmentOverride
        let limit = SimulatorBootPlan.bootWaitLimit
        let deadline = ContinuousClock.now.advanced(by: .seconds(limit))
        ArmadorLog.output.info("\(SimulatorBootPlan.startLine(name: target.device, udid: udid, limit: limit))")

        // The state before the call decides "already running"; the boot's own answer only for a device
        // that was not listed as booted.
        var outcome = await SimulatorBootPlan.outcomeBeforeBoot(listedState: listedState(udid, target)) ?? .booted
        if outcome == .alreadyBooted {
            ArmadorLog.output.info("\(SimulatorBootPlan.alreadyBootedLine(name: target.device))")
        }
        // Captured, not streamed: the benign already-booted refusal would otherwise print as an error
        // on every warm run, and a real failure's text is carried in the thrown error instead.
        do {
            if outcome == .booted {
                try await Shell.run("xcrun",
                                    ["simctl", "boot", udid],
                                    environment: toolchain,
                                    echo: false,
                                    stream: false,
                                    timeout: timeLeft(for: .boot, until: deadline, udid, target))
            }
        } catch let error as CommandError {
            let state = await listedState(udid, target)
            if let bound = error.timedOutAfter {
                throw SimulatorBootError.timedOut(udid: udid, step: .stopped(.boot, bound: bound), limit: limit, state: state)
            }
            // A thrown `CommandError` is a non-zero exit, so `.booted` cannot come back here.
            guard SimulatorBootPlan.classify(exitCode: error.exitCode,
                                             output: error.output,
                                             listedState: state) == .alreadyBooted else {
                throw SimulatorBootError.bootFailed(udid: udid,
                                                    exitCode: error.exitCode,
                                                    output: error.output,
                                                    state: state)
            }
            ArmadorLog.output.info("\(SimulatorBootPlan.alreadyBootedLine(name: target.device))")
            outcome = .alreadyBooted
        }

        // Wait for the boot to finish: a grant or an install against a mid-boot device can be lost. No
        // `-b`: the device is booted or booting by now.
        let remaining = try await timeLeft(for: .bootstatus, until: deadline, udid, target)
        ArmadorLog.output.info("\(SimulatorBootPlan.bootstatusLine(after: outcome, name: target.device, remaining: remaining))")
        do {
            try await Shell.run("xcrun", ["simctl", "bootstatus", udid], environment: toolchain, echo: false, timeout: remaining)
        } catch let error as CommandError {
            let state = await listedState(udid, target)
            if let bound = error.timedOutAfter {
                throw SimulatorBootError.timedOut(udid: udid,
                                                  step: .stopped(.bootstatus, bound: bound),
                                                  limit: limit,
                                                  state: state)
            }
            throw SimulatorBootError.waitFailed(udid: udid, exitCode: error.exitCode, output: error.output, state: state)
        }
        return outcome
    }

    /// The bound `command` runs under: what is left of the budget. Throws
    /// `SimulatorBootError.timedOut` when nothing is.
    private static func timeLeft(for command: SimulatorBootError.BootCommand,
                                 until deadline: ContinuousClock.Instant,
                                 _ udid: String,
                                 _ target: SimulatorTarget) async throws -> TimeInterval {
        guard let remaining = SimulatorBootPlan.remainingWait(until: deadline, now: .now) else {
            throw await SimulatorBootError.timedOut(udid: udid,
                                                    step: .notStarted(command),
                                                    limit: SimulatorBootPlan.bootWaitLimit,
                                                    state: listedState(udid, target))
        }
        return remaining
    }

    /// The device's state as `simctl list devices` reports it, for a diagnosis. Itself bounded and
    /// best-effort: a read meant to explain a hang must not become one.
    static func listedState(_ udid: String, _ target: SimulatorTarget) async -> String? {
        guard let output = try? await Shell.run("xcrun",
                                                ["simctl", "list", "devices"],
                                                echo: false,
                                                stream: false,
                                                timeout: 30) else {
            return nil
        }
        return SimulatorBootPlan.listedState(ofUDID: udid,
                                             heading: target.heading,
                                             osVersion: target.osVersion,
                                             inListOutput: output)
    }
}
