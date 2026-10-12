//
//  SimulatorBoot.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The ONE way armador boots a simulator and waits for it (TC-114) — `sim-prep`, `run` and `shot` all
//  come through here, so none of them can wait on a device forever again. `simctl boot`, then
//  `simctl bootstatus`, both under one deadline (``SimulatorBootPlan/bootWaitLimit``). A failed boot
//  is fatal unless the device turns out to be booted already; a wait that hits the deadline is fatal
//  too. Either way the error names the UDID and the state `simctl list devices` reports, where the old
//  `try? simctl boot` + unbounded `bootstatus` printed simctl's one EINVAL line and then nothing for
//  29 minutes. The pure decisions live in `SimulatorBootPlan` (ArmadorCore) and are unit-tested there.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

enum SimulatorBoot {
    /// Boot `udid` (tolerating only "already booted") and block until it has finished booting, all
    /// inside ``SimulatorBootPlan/bootWaitLimit``. Throws ``SimulatorBootError`` otherwise.
    ///
    /// - Returns: ``SimulatorBootOutcome/booted`` when this call started the device,
    ///   ``SimulatorBootOutcome/alreadyBooted`` when it was booted already (`armador test` names which in
    ///   its `▶ device:` line); never ``SimulatorBootOutcome/failed``, which throws instead.
    @discardableResult
    static func bootAndWait(udid: String,
                            target: SimulatorTarget,
                            developerDirectory: DeveloperDirectory) async throws -> SimulatorBootOutcome {
        let toolchain = developerDirectory.environmentOverride
        let limit = SimulatorBootPlan.bootWaitLimit
        let deadline = Date().addingTimeInterval(limit)
        ArmadorLog.output.info("→ booting \(udid) (boot + wait bounded at \(Int(limit)) s)")

        // Captured, not streamed: the benign already-booted refusal would otherwise print as an error
        // on every warm run, and a real failure's text is carried in the thrown error instead.
        var outcome = SimulatorBootOutcome.booted
        do {
            try await Shell.run("xcrun",
                                ["simctl", "boot", udid],
                                environment: toolchain,
                                echo: false,
                                stream: false,
                                timeout: limit)
        } catch let error as CommandError {
            let state = await listedState(udid, target)
            if error.timedOutAfter != nil {
                throw SimulatorBootError.timedOut(udid: udid, limit: limit, state: state)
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
            ArmadorLog.output.info("✓ \(udid) was already booted")
            outcome = .alreadyBooted
        }

        // Block until the boot actually finishes — a TCC grant or an install against a mid-boot
        // device can be lost. No `-b`: the device is booted or booting by now, and a boot that failed
        // has already thrown above.
        guard let remaining = SimulatorBootPlan.remainingWait(until: deadline, now: Date()) else {
            throw await SimulatorBootError.timedOut(udid: udid, limit: limit, state: listedState(udid, target))
        }
        ArmadorLog.output.info("→ waiting for \(udid) to finish booting (\(Int(remaining.rounded())) s left)")
        do {
            try await Shell.run("xcrun", ["simctl", "bootstatus", udid], environment: toolchain, echo: false, timeout: remaining)
        } catch let error as CommandError {
            let state = await listedState(udid, target)
            if error.timedOutAfter != nil {
                throw SimulatorBootError.timedOut(udid: udid, limit: limit, state: state)
            }
            throw SimulatorBootError.waitFailed(udid: udid, exitCode: error.exitCode, output: error.output, state: state)
        }
        return outcome
    }

    /// The device's state as `simctl list devices` reports it, for a diagnosis. Itself bounded and
    /// best-effort: a read meant to explain a hang must not become one. Internal so the boot's two
    /// steps share it.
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
