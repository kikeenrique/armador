//
//  SimulatorBootPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The pure decisions behind armador's simulator boot (TC-114): is a `simctl boot` result a boot, the
//  already-booted success, or a failure; and how long may the wait for the boot to finish still run.
//  Until TC-114 the boot ran under `try?` — every failure was swallowed — and the `simctl bootstatus`
//  after it had no bound, so a boot that failed with `NSPOSIXErrorDomain code=22 (Invalid argument)`
//  left `armador sim-prep visionos` waiting, silent, until GitHub killed the step 29 minutes later.
//  Now only the already-booted refusal is tolerated, and the wait has a deadline.
//

import Foundation
import ReleaseCore

public enum SimulatorBootPlan {
    /// The most the whole boot — `simctl boot` plus the wait for it to finish — may take, in seconds.
    ///
    /// Chosen from the green CI logs, not guessed: a visionOS `sim-prep` boot is ready in about 13 s,
    /// and the slowest green boot measured, an iOS boot straight after `sim-erase` (the first boot
    /// migrates the fresh data volume), takes about 55 s. Five minutes is over five times the slowest
    /// one, so a slow-but-healthy boot never trips it, and still a sixth of the 29-minute step limit
    /// that ended the red run — a device that will not boot is a red step with a diagnosis long before
    /// the CI service kills the step with none.
    public static let bootWaitLimit: TimeInterval = 300

    /// The text `simctl boot` prints when it refuses a device that is already booted (CoreSimulator
    /// `SimError` 405, `simctl` exit 149).
    public static let alreadyBootedMessage = "Unable to boot device in current state: Booted"

    /// Classify one `simctl boot` result.
    ///
    /// - Parameters:
    ///   - exitCode: `simctl boot`'s exit status.
    ///   - output: what it printed (stdout and stderr).
    ///   - listedState: the device's state as `simctl list devices` reports it right after the
    ///     failure, or nil when that read gave nothing. Preferred over the message when known: it is
    ///     the device's actual state rather than a wording `simctl` may change.
    /// - Returns: ``SimulatorBootOutcome/booted`` for exit 0; ``SimulatorBootOutcome/alreadyBooted``
    ///   when the device is booted (listed `Booted`, or — with no listed state — `simctl`'s own
    ///   already-booted message); ``SimulatorBootOutcome/failed`` for anything else.
    public static func classify(exitCode: Int32, output: String, listedState: String?) -> SimulatorBootOutcome {
        guard exitCode != 0 else {
            return .booted
        }
        if let listedState {
            return listedState == "Booted" ? .alreadyBooted : .failed
        }
        return output.contains(alreadyBootedMessage) ? .alreadyBooted : .failed
    }

    /// The seconds left before `deadline`, or nil once it has passed — the bound the next step of the
    /// boot runs under.
    public static func remainingWait(until deadline: Date, now: Date) -> TimeInterval? {
        let remaining = deadline.timeIntervalSince(now)
        return remaining > 0 ? remaining : nil
    }

    /// The state `simctl list devices` output reports for `udid` in the `-- <heading> <osVersion> --`
    /// section (`Booted`, `Shutdown`, `Booting`, …), or nil when the device is not listed there.
    public static func listedState(ofUDID udid: String,
                                   heading: String,
                                   osVersion: String,
                                   inListOutput output: String) -> String? {
        SimulatorList.devices(heading: heading, osVersion: osVersion, inListOutput: output)
            .first { $0.udid == udid }?
            .state
    }
}
