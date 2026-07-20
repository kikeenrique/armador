//
//  ReplayForwardingTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("ReplayForwarding")
struct ReplayForwardingTests {
    @Test("REPLAY_* travel with the TEST_RUNNER_ prefix")
    func forwards() {
        let variables = ReplayForwarding.forwardedVariables(from: ["REPLAY_RECORD_MODE": "once"])
        #expect(variables == ["TEST_RUNNER_REPLAY_RECORD_MODE": "once"])
    }

    @Test("an explicit TEST_RUNNER_ value wins")
    func explicitWins() {
        let variables = ReplayForwarding.forwardedVariables(from: [
            "REPLAY_PLAYBACK_MODE": "strict",
            "TEST_RUNNER_REPLAY_PLAYBACK_MODE": "lenient"
        ])
        #expect(variables.isEmpty)
    }

    @Test("nothing set forwards nothing")
    func nothingSet() {
        #expect(ReplayForwarding.forwardedVariables(from: [:]).isEmpty)
    }
}
