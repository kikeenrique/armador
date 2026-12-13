//
//  TestPartOutcome.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How one run of `armador test-parts` ended: its exit code and wall time, and the group's verdict over
/// all of them.
public struct TestPartOutcome: Equatable, Sendable {
    /// The run's file label (``TestPartRun/runLabel``).
    public let label: String
    /// The `--device` it ran on.
    public let device: String
    /// The child `armador test`'s exit code; `0` is green.
    public let exitCode: Int32
    /// The child's wall time, in seconds.
    public let wallSeconds: Double

    /// `✓ UITests-iOS-DuoCover — duo-cover, green, wall 7:41` or `❌ … — ipad, exit 65, wall …`.
    public var line: String {
        let verdict = exitCode == 0 ? "green" : "exit \(exitCode)"
        return "\(exitCode == 0 ? "✓" : "❌") \(label) — \(device), \(verdict), wall \(Self.wall(wallSeconds))"
    }

    /// An outcome with every field given.
    public init(label: String, device: String, exitCode: Int32, wallSeconds: Double) {
        self.label = label
        self.device = device
        self.exitCode = exitCode
        self.wallSeconds = wallSeconds
    }

    /// `seconds` as `m:ss`, rounded to the second.
    public static func wall(_ seconds: Double) -> String {
        let total = Int(seconds.rounded())
        return "\(total / 60):" + (total % 60 < 10 ? "0" : "") + "\(total % 60)"
    }

    /// The group's exit code: nil when every run is green, else the first red run's in `outcomes`
    /// order, so any red run reds the group.
    public static func exitCode(of outcomes: [TestPartOutcome]) -> Int32? {
        outcomes.first { $0.exitCode != 0 }?.exitCode
    }
}
