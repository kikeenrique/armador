//
//  EnvironmentVariablesTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ReleaseCore
import Testing

@Suite("EnvironmentVariables")
struct EnvironmentVariablesTests {
    @Test("Removing drops the named keys and keeps everything else untouched")
    func removesNamedKeys() {
        // Given: an environment with two variables to drop and two to keep.
        let environment = ["A": "1", "B": "2", "C": "", "D": "false"]

        // When: A and C are removed.
        let result = EnvironmentVariables.removing(["A", "C"], from: environment)

        // Then: they are absent (not emptied), and B and D keep their values.
        #expect(result == ["B": "2", "D": "false"])
    }

    @Test("Removing a key that is not there is a no-op")
    func missingKeyIsNoOp() {
        // Given / When: a key the environment does not carry.
        let result = EnvironmentVariables.removing(["GITHUB_ACTIONS"], from: ["PATH": "/usr/bin"])

        // Then: the environment is unchanged.
        #expect(result == ["PATH": "/usr/bin"])
    }
}
