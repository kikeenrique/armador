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
    /// The boot did not finish inside ``SimulatorBootPlan/bootWaitLimit``.
    case timedOut(udid: String, limit: TimeInterval, state: String?)
    /// `simctl bootstatus` itself failed before the device finished booting.
    case waitFailed(udid: String, exitCode: Int32, output: String, state: String?)

    public var description: String {
        switch self {
        case let .bootFailed(udid, exitCode, output, state):
            """
            `simctl boot \(udid)` failed (exit \(exitCode)) and the device is not booted — \
            state: \(Self.describe(state)). simctl said:
            \(Self.trimmed(output))
            Not waiting on a device that will not boot.
            """
        case let .timedOut(udid, limit, state):
            """
            simulator \(udid) did not finish booting within \(Int(limit.rounded())) s — \
            state: \(Self.describe(state)).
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

    static func trimmed(_ output: String) -> String {
        let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        return text.isEmpty ? "(nothing)" : text
    }
}
