//
//  TestPartsGroup.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The parts `armador test-parts <group>` starts together, each on its own simulator.
public struct TestPartsGroup: Decodable, Equatable, Sendable {
    /// The name the command line selects the group by.
    public let name: String
    /// The parts, started together.
    public let parts: [TestPart]

    /// Every run of the group, part by part, each part's runs in order.
    public var runs: [TestPartRun] {
        parts.flatMap(\.runs)
    }

    /// A group with every field given.
    public init(name: String, parts: [TestPart]) {
        self.name = name
        self.parts = parts
    }
}
