//
//  SimulatorPairTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("SimulatorPair parsing (`simctl list pairs -j`)")
struct SimulatorPairTests {
    @Test("an empty pairs object is no pair")
    func empty() throws {
        // Given: the listing of a machine with no watch paired.
        let output = """
        {
          "pairs" : {

          }
        }
        """
        // When/Then: no pair.
        #expect(try SimulatorPair.pairs(inListOutput: output).isEmpty)
    }

    @Test("each pair gives its identifier, both members and its state, sorted by identifier")
    func pairs() throws {
        // Given: two pairs, listed out of order.
        let output = """
        {
          "pairs" : {
            "BBBB0000-0000-0000-0000-000000000002" : {
              "watch" : { "name" : "Watch B", "udid" : "WB", "state" : "Shutdown" },
              "phone" : { "name" : "Phone B", "udid" : "PB", "state" : "Shutdown" },
              "state" : "(active, disconnected)"
            },
            "AAAA0000-0000-0000-0000-000000000001" : {
              "watch" : { "name" : "Watch A", "udid" : "WA", "state" : "Booted" },
              "phone" : { "name" : "Phone A", "udid" : "PA", "state" : "Booted" },
              "state" : "(active, connected)"
            }
          }
        }
        """

        // When: the listing is parsed.
        let pairs = try SimulatorPair.pairs(inListOutput: output)

        // Then: both pairs, A first, with every field read.
        #expect(pairs == [
            SimulatorPair(pairUDID: "AAAA0000-0000-0000-0000-000000000001",
                          watch: .init(name: "Watch A", udid: "WA", state: "Booted"),
                          phone: .init(name: "Phone A", udid: "PA", state: "Booted"),
                          state: "(active, connected)"),
            SimulatorPair(pairUDID: "BBBB0000-0000-0000-0000-000000000002",
                          watch: .init(name: "Watch B", udid: "WB", state: "Shutdown"),
                          phone: .init(name: "Phone B", udid: "PB", state: "Shutdown"),
                          state: "(active, disconnected)")
        ])
    }

    @Test("text that is not the pair listing throws")
    func unreadable() {
        // Given/When/Then: a text listing instead of JSON throws rather than reading as no pair.
        #expect(throws: (any Error).self) {
            try SimulatorPair.pairs(inListOutput: "== Device Pairs ==")
        }
    }
}
