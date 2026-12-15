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

    @Test("the listing simctl prints for one pair reads, before and after a run",
          arguments: [
              ("Shutdown", "(active, disconnected)"),
              ("Booted", "(active, connected)")
          ])
    func observedListing(watch: String, pair: String) throws {
        // Given: one pair in the shape and spacing `xcrun simctl list pairs -j` prints, with the states
        // seen after `sim-ensure watchos` (watch off, phone on) and after a watch run (both on).
        let phone = "Booted"
        let output = """
        {
          "pairs" : {
            "5E0C3A71-2B4D-4F6A-9C8E-1D2F3A4B5C6D" : {
              "watch" : { "name" : "Example Watch", "udid" : "7A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D", "state" : "\(watch)" },
              "phone" : { "name" : "Example iPhone", "udid" : "8B2C3D4E-5F6A-4B7C-9D8E-0F1A2B3C4D5E", "state" : "\(phone)" },
              "state" : "\(pair)"
            }
          }
        }
        """

        // When: the listing is parsed.
        let pairs = try SimulatorPair.pairs(inListOutput: output)

        // Then: the one pair, with both members and its state as listed.
        #expect(pairs == [
            SimulatorPair(pairUDID: "5E0C3A71-2B4D-4F6A-9C8E-1D2F3A4B5C6D",
                          watch: .init(name: "Example Watch",
                                       udid: "7A1B2C3D-4E5F-4A6B-8C7D-9E0F1A2B3C4D",
                                       state: watch),
                          phone: .init(name: "Example iPhone",
                                       udid: "8B2C3D4E-5F6A-4B7C-9D8E-0F1A2B3C4D5E",
                                       state: phone),
                          state: pair)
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
