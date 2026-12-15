//
//  SimulatorPairListing.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The JSON `simctl list pairs -j` prints, keyed by pair identifier; ``SimulatorPair`` reads it.
struct SimulatorPairListing: Decodable {
    struct Entry: Decodable {
        let watch: SimulatorPair.Member
        let phone: SimulatorPair.Member
        let state: String?
    }

    let pairs: [String: Entry]
}
