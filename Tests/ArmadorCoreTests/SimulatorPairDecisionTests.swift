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

    @Test("a watch paired with another phone is refused before the companion phone is created")
    func refusalBeforeCreatingThePhone() {
        // Given: the watch exists and is paired, and this checkout's phone does not exist yet, so the
        // pair is necessarily with another phone.
        // When: the ensure is planned from the listings.
        let steps = SimulatorWatchEnsurePlan.steps(watchUDID: "watch-udid", phoneUDID: nil, pairs: [pair])

        // Then: the refusal is the only step; nothing is created.
        #expect(steps == [.refuse(pair)])
    }

    @Test("a watch paired with a phone other than the existing companion is refused before anything else")
    func refusalBeforeAnythingWhenBothExist() {
        // Given/When: both devices exist and the watch's pair names another phone.
        let steps = SimulatorWatchEnsurePlan.steps(watchUDID: "watch-udid", phoneUDID: "phone-udid", pairs: [pair])

        // Then: refused first, with no ensure or pair step.
        #expect(steps == [.refuse(pair)])
    }

    @Test("with nothing to refuse the phone is ensured, then the watch, then the pair",
          arguments: [
              (watch: nil, phone: nil),
              (watch: "watch-udid", phone: "other-phone-udid"),
              (watch: "unpaired-watch", phone: nil)
          ] as [(watch: String?, phone: String?)])
    func orderWithoutRefusal(devices: (watch: String?, phone: String?)) {
        // Given: no watch yet, a watch paired with this checkout's phone, or an existing unpaired watch.
        // When: the ensure is planned.
        let steps = SimulatorWatchEnsurePlan.steps(watchUDID: devices.watch, phoneUDID: devices.phone, pairs: [pair])

        // Then: the phone first, so a missing iOS pin stops before a watch is created, then the pair.
        #expect(steps == [.ensurePhone, .ensureWatch, .pair])
    }
}
