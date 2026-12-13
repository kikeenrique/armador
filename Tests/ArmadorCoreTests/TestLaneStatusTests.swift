//
//  TestLaneStatusTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("TestLaneStatus")
struct TestLaneStatusTests {
    @Test("Exit 0 or no exit code is success")
    func success() {
        // Given/When/Then:a green invocation, either way it is spelled.
        #expect(TestLaneStatus(exitCode: nil) == .success)
        #expect(TestLaneStatus(exitCode: 0) == .success)
    }

    @Test("Any non-zero exit is failed", arguments: [Int32(65), 3, 1])
    func failed(exitCode: Int32) {
        // Given/When/Then:red tests, the 0-test tripwire, xcsift failing — all red.
        #expect(TestLaneStatus(exitCode: exitCode) == .failed)
    }
}
