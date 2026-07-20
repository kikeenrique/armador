//
//  ReplayForwarding.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Forward Replay record/playback mode into the test host (from mise/lib/test-common.sh
//  `forward_replay_env`): xcodebuild strips unprefixed env vars before injecting into the simulator
//  test process, so `REPLAY_RECORD_MODE` must travel as `TEST_RUNNER_REPLAY_RECORD_MODE`. An explicit
//  `TEST_RUNNER_` value already in the environment wins. Pure and unit-testable.
//

public enum ReplayForwarding {
    static let forwarded = ["REPLAY_RECORD_MODE", "REPLAY_PLAYBACK_MODE"]

    /// The `TEST_RUNNER_`-prefixed variables to export, derived from `environment`.
    public static func forwardedVariables(from environment: [String: String]) -> [String: String] {
        var variables: [String: String] = [:]
        for key in forwarded {
            let prefixed = "TEST_RUNNER_\(key)"
            if let value = environment[key], !value.isEmpty, environment[prefixed]?.isEmpty != false {
                variables[prefixed] = value
            }
        }
        return variables
    }
}
