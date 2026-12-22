//
//  SimulatorBootError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Why armador's simulator boot stopped the run instead of waiting on a device that would not come up.
///
/// Every case carries the device's state as `simctl list devices` reported it at the time (nil when
/// that read gave nothing), so a red log says what the device was doing.
public enum SimulatorBootError: Error, CustomStringConvertible, Equatable {
    /// `simctl boot` failed for a reason other than "already booted".
    case bootFailed(udid: String, exitCode: Int32, output: String, state: String?)
    /// The boot did not finish inside its budget, `limit` (``SimulatorBootPlan/bootWaitLimit``); `step`
    /// says where the time ran out.
    case timedOut(udid: String, step: TimedOutStep, limit: TimeInterval, state: String?)
    /// `simctl bootstatus` itself failed before the device finished booting.
    case waitFailed(udid: String, exitCode: Int32, output: String, state: String?)

    /// A `simctl` command of the boot, as a message names it.
    public enum BootCommand: String, Sendable {
        /// The command that starts the device.
        case boot = "simctl boot"
        /// The command that waits until the device has finished booting.
        case bootstatus = "simctl bootstatus"
    }

    /// Where a boot that ran out of time was.
    public enum TimedOutStep: Sendable, Equatable {
        /// The command was still running after `bound` seconds, what was left of the budget when it
        /// started, and was stopped.
        case stopped(BootCommand, bound: TimeInterval)
        /// The budget was spent before the command could start.
        case notStarted(BootCommand)
    }

    public var description: String {
        switch self {
        case let .bootFailed(udid, exitCode, output, state):
            """
            `simctl boot \(udid)` failed (exit \(exitCode)) and the device is not booted — \
            state: \(Self.describe(state)). simctl said:
            \(Self.trimmed(output))
            Not waiting on a device that will not boot.
            """
        case let .timedOut(udid, .stopped(.bootstatus, bound), limit, "Booted"):
            """
            simulator \(udid) is listed as booted, but `simctl bootstatus` did not confirm that the boot \
            finished within \(Self.seconds(bound)) and was stopped (boot + wait budget: \(Self.seconds(limit))).
            """
        case let .timedOut(udid, .stopped(command, bound), limit, state):
            """
            `\(command.rawValue) \(udid)` was stopped at its \(Self.seconds(bound)) bound \
            (boot + wait budget: \(Self.seconds(limit))) — state: \(Self.describe(state)).
            """
        case let .timedOut(udid, .notStarted(command), limit, state):
            """
            the \(Self.seconds(limit)) boot + wait budget of simulator \(udid) was spent before \
            `\(command.rawValue)` could start — state: \(Self.describe(state)).
            """
        case let .waitFailed(udid, exitCode, output, state):
            """
            `simctl bootstatus \(udid)` failed (exit \(exitCode)) — state: \(Self.describe(state)). \
            simctl said:
            \(Self.trimmed(output))
            """
        }
    }

    /// The listed state, or a plain statement that the device was not listed.
    static func describe(_ state: String?) -> String {
        state ?? "not listed by `simctl list devices`"
    }

    static func seconds(_ interval: TimeInterval) -> String {
        "\(Int(interval.rounded())) s"
    }

    static func trimmed(_ output: String) -> String {
        let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "(nothing)" : text
    }
}
