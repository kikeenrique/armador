//
//  CrashWindow.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// How far back `armador crashes` looks: its `--since` value, a whole number of minutes, hours or days
/// (`90m`, `24h`, `7d`).
public struct CrashWindow: Sendable, Equatable {
    /// The value as typed, for the report's heading.
    public let text: String
    /// Its length in seconds.
    public let seconds: TimeInterval

    /// The window `text` names, nil when it is not `<whole number><m|h|d>` above zero.
    public init?(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        guard let unit = trimmed.last, let amount = Int(trimmed.dropLast()), amount > 0 else {
            return nil
        }
        let unitSeconds: TimeInterval
        switch unit {
        case "m":
            unitSeconds = 60
        case "h":
            unitSeconds = 3600
        case "d":
            unitSeconds = 86400
        default:
            return nil
        }
        self.text = trimmed
        seconds = TimeInterval(amount) * unitSeconds
    }

    /// The window's start for a report read at `now`.
    public func start(now: Date) -> Date {
        now.addingTimeInterval(-seconds)
    }
}
