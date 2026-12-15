//
//  SimulatorPairDecisionTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("SimulatorPairDecision")
struct SimulatorPairDecisionTests {
    private let pair = SimulatorPair(pairUDID: "pair-one",
                                     watch: .init(name: "Watch", udid: "watch-udid"),
                                     phone: .init(name: "Other Phone", udid: "other-phone-udid"))

    @Test("a watch with no pair needs pairing")
    func pairNeeded() {
        // Given/When: no pair lists the watch. Then: pair it.
        #expect(SimulatorPairDecision.decide(watchUDID: "watch-udid", phoneUDID: "phone-udid", pairs: []) == .pairNeeded)
        #expect(SimulatorPairDecision.decide(watchUDID: "another-watch", phoneUDID: "phone-udid", pairs: [pair])
            == .pairNeeded)
    }

    @Test("a watch already paired with the phone is left as it is")
    func paired() {
        // Given/When: the pair lists the watch with this phone. Then: nothing to do.
        #expect(SimulatorPairDecision.decide(watchUDID: "watch-udid", phoneUDID: "other-phone-udid", pairs: [pair])
            == .paired(pairUDID: "pair-one"))
    }

    @Test("a watch paired with another phone is refused, never unpaired")
    func foreign() throws {
        // Given/When: the watch is paired with the other phone, and the run wants its own phone.
        let decision = SimulatorPairDecision.decide(watchUDID: "watch-udid", phoneUDID: "phone-udid", pairs: [pair])

        // Then: refused, with a line naming both phones and the pair to unpair by hand.
        #expect(decision == .foreignPair(pair))
        let refusal = try #require(decision.refusal(watch: "Watch", phone: "My Phone"))
        #expect(refusal.contains("'Watch' is paired with 'Other Phone' (other-phone-udid), not with 'My Phone'"))
        #expect(refusal.contains("armador never unpairs"))
        #expect(refusal.contains("xcrun simctl unpair pair-one"))
        #expect(SimulatorPairDecision.pairNeeded.refusal(watch: "Watch", phone: "My Phone") == nil)
    }
}
