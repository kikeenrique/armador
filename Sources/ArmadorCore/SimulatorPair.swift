//
//  SimulatorPair.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One watch-and-phone pair, as `xcrun simctl list pairs -j` lists it.
public struct SimulatorPair: Equatable, Sendable {
    /// One side of the pair.
    public struct Member: Equatable, Sendable, Decodable {
        public let name: String
        public let udid: String
        public let state: String?

        public init(name: String, udid: String, state: String? = nil) {
            self.name = name
            self.udid = udid
            self.state = state
        }
    }

    /// The pair's own identifier: the key `pairs` files it under, and what `simctl unpair` takes.
    public let pairUDID: String
    public let watch: Member
    public let phone: Member
    /// The pair's state as `simctl` words it (`(active, connected)`); nil when not listed.
    public let state: String?

    public init(pairUDID: String, watch: Member, phone: Member, state: String? = nil) {
        self.pairUDID = pairUDID
        self.watch = watch
        self.phone = phone
        self.state = state
    }

    /// Every pair in `simctl list pairs -j` output, sorted by pair identifier so the order is stable.
    ///
    /// The shape is `{"pairs": {"<pair udid>": {"watch": {name, udid, state}, "phone": {…}, "state": …}}}`;
    /// an empty `pairs` object is no pair. Throws when the text is not that JSON.
    public static func pairs(inListOutput output: String) throws -> [SimulatorPair] {
        let listing = try JSONDecoder().decode(SimulatorPairListing.self, from: Data(output.utf8))
        return listing.pairs.keys.sorted().compactMap { key in
            listing.pairs[key].map { SimulatorPair(pairUDID: key, watch: $0.watch, phone: $0.phone, state: $0.state) }
        }
    }
}
