//
//  TestLaneStatusTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("TestLaneStatus")
struct TestLaneStatusTests {
    @Test("Exit 0 or no exit code is success")
    func success() {
        // Given / When / Then: a green invocation, either way it is spelled.
        #expect(TestLaneStatus(watchdogFired: false, exitCode: nil) == .success)
        #expect(TestLaneStatus(watchdogFired: false, exitCode: 0) == .success)
    }

    @Test("Any non-zero exit without the watchdog is failed", arguments: [Int32(65), 3, 1])
    func failed(exitCode: Int32) {
        // Given / When / Then: red tests, the 0-test tripwire, xcsift failing — all red, none killed.
        #expect(TestLaneStatus(watchdogFired: false, exitCode: exitCode) == .failed)
    }

    @Test("The watchdog stopping xcodebuild is incomplete, whatever the exit code")
    func incomplete() {
        // Given / When / Then: the watchdog wins over the code it produced.
        #expect(TestLaneStatus(watchdogFired: true, exitCode: 4) == .incomplete)
        #expect(TestLaneStatus(watchdogFired: true, exitCode: nil) == .incomplete)
    }
}
