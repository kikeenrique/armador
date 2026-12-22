//
//  SimulatorBootPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The pure decisions behind armador's simulator boot: whether a `simctl boot` result is a boot, the
/// already-booted success or a failure, and how long the wait for it may still run.
///
/// Only the already-booted refusal is tolerated and the wait has a deadline, so a device that will not
/// boot is a red step with a diagnosis rather than a silent hang
/// (`reference/gotchas.md` § `simctl boot` failing with EINVAL, then silence).
public enum SimulatorBootPlan {
    /// The most the whole boot — `simctl boot` plus the wait for it to finish — may take, in seconds.
    ///
    /// Several times the slowest healthy boot (an iOS boot right after `sim-erase`, which migrates the
    /// fresh data volume), and still minutes: no CI step carries a time limit, so a dead boot is ended
    /// by this bound.
    public static let bootWaitLimit: TimeInterval = 300

    /// The text `simctl boot` prints when it refuses a device that is already booted (CoreSimulator
    /// `SimError` 405, `simctl` exit 149).
    public static let alreadyBootedMessage = "Unable to boot device in current state: Booted"

    /// What the device's state before any boot call already decides: ``SimulatorBootOutcome/alreadyBooted``
    /// for a device `simctl list devices` lists as `Booted`, so no `simctl boot` is issued; nil when the
    /// boot has to run (any other state, or no state read).
    ///
    /// The state before the call is the truth for "was already running": `simctl boot`'s answer is not,
    /// since its exit status for a device that already runs is not reliably the refusal
    /// ``alreadyBootedMessage`` names, and a 0 there would read as a boot this run made.
    public static func outcomeBeforeBoot(listedState: String?) -> SimulatorBootOutcome? {
        listedState == "Booted" ? .alreadyBooted : nil
    }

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

    /// The line printed before `simctl boot`: the device by its name, its identifier beside it because
    /// two devices can share a name, and the bound.
    ///
    /// Worded to be true whether the device is off or already running: the state is read after this
    /// line.
    public static func startLine(name: String, udid: String, limit: TimeInterval = bootWaitLimit) -> String {
        "→ making sure \(name) is booted (\(udid); boot + wait bounded at \(Int(limit)) s)"
    }

    /// The line printed when `simctl boot` answered that the device already runs.
    public static func alreadyBootedLine(name: String) -> String {
        "✓ \(name) is already booted"
    }

    /// The line printed before the wait for a boot this call started, with the seconds left of the bound.
    public static func waitLine(name: String, remaining: TimeInterval) -> String {
        "→ waiting for \(name) to finish booting (\(Int(remaining.rounded())) s left)"
    }

    /// The line printed before `simctl bootstatus` runs on a device that was already running, with the
    /// seconds left of the bound: the check can take all of them, and a run that waits says so.
    public static func checkLine(name: String, remaining: TimeInterval) -> String {
        "→ checking that \(name) has finished booting (\(Int(remaining.rounded())) s left)"
    }

    /// The line printed before `simctl bootstatus`: ``waitLine(name:remaining:)`` for a boot this call
    /// started, ``checkLine(name:remaining:)`` for a device that was already running.
    public static func bootstatusLine(after outcome: SimulatorBootOutcome,
                                      name: String,
                                      remaining: TimeInterval) -> String {
        outcome == .booted ? waitLine(name: name, remaining: remaining) : checkLine(name: name, remaining: remaining)
    }

    /// The seconds left before `deadline`, or nil once it has passed — the bound the next step of the
    /// boot runs under.
    ///
    /// On the continuous clock, the one `Shell.run`'s bound sleeps on: a change of the Mac's date moves
    /// neither, and time the Mac spends asleep counts against both.
    public static func remainingWait(until deadline: ContinuousClock.Instant,
                                     now: ContinuousClock.Instant) -> TimeInterval? {
        let remaining = now.duration(to: deadline) / .seconds(1)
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
