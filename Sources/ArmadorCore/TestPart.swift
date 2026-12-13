//
//  TestPart.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One part of a test-parts group: one of this worktree's simulators and the runs it takes, one after
/// another in file order, while the group's other parts run on their own simulators at the same time
/// (`specs/build-and-commands.md` § Tests, *`test-parts`*).
///
/// The iPhone Duo's two displays are one simulator, so its cover and inner runs are two runs of one
/// part: the second starts when the first has ended, and each child's UI tests set the hinge for its
/// display with `XCUIDevice.hinge`.
public struct TestPart: Decodable, Equatable, Sendable {
    /// The name the console and the closing lines give the part (`iphone`, `ipad`, `duo`).
    public let name: String
    /// The runs, in the order they go.
    public let runs: [TestPartRun]

    /// The `[env]` variable of the simulator the part runs on — its first run's
    /// (``TestPartRun/simulatorVariable``); a rule keeps every run on it.
    public var simulatorVariable: String? {
        runs.first?.simulatorVariable
    }

    /// A part with every field given.
    public init(name: String, runs: [TestPartRun]) {
        self.name = name
        self.runs = runs
    }
}
