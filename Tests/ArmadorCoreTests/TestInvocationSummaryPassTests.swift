//
//  TestInvocationSummaryPassTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The second, internal xcsift pass and the near-allowance check the invocation derives
/// (`specs/build-and-commands.md` § After every run: the timing line, the near-allowance warning, the run
/// summary).
@Suite("TestInvocation summary pass")
struct TestInvocationSummaryPassTests {
    private func invocation(defaultAllowance: Double = TestInvocation.defaultAllowanceSeconds,
                            slowThreshold: Double = TestInvocation.slowTestThresholdSeconds) -> TestInvocation {
        TestInvocation(scheme: "ExampleApp-Tests",
                       destination: "platform=macOS",
                       workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
                       resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-Unit.xcresult"),
                       parallel: false,
                       workers: nil,
                       defaultAllowance: defaultAllowance,
                       slowThreshold: slowThreshold)
    }

    @Test("The summary pass is JSON at the lower of the slow and near-allowance thresholds")
    func lowerThresholdWins() {
        // Given/When: the defaults (1 s slow, 84 s near) and a slow threshold raised past 84 s.
        let defaults = invocation().xcsiftSummaryArguments
        let raised = invocation(slowThreshold: 200).xcsiftSummaryArguments

        // Then: each pass asks for the lower of the two, so both lists can be filtered from it.
        #expect(defaults == ["-f", "json", "--slow-threshold", "1.0"])
        #expect(raised == ["-f", "json", "--slow-threshold", "84.0"])
    }

    @Test("With the slow listing and the allowance both off, the pass carries no threshold")
    func bothOff() {
        // Given/When: `--slow-threshold 0 --default-allowance 0`.
        let arguments = invocation(defaultAllowance: 0, slowThreshold: 0).xcsiftSummaryArguments

        // Then: a plain JSON pass.
        #expect(arguments == ["-f", "json"])
    }

    @Test("The user-facing TOON pass is unchanged by the summary pass")
    func toonPassUnchanged() {
        // Given/When: the default invocation.
        let arguments = invocation().xcsiftArguments

        // Then: `--slow-threshold` keeps its meaning on the pass the lane log shows.
        #expect(arguments == ["-w", "-f", "toon", "--slow-threshold", "1.0"])
    }

    @Test("The near-allowance check follows --default-allowance")
    func nearAllowanceFollowsAllowance() {
        // Given/When/Then: the default 120 s gives 84 s; a moved 200 s gives 140 s; 0 is off.
        #expect(invocation().nearAllowanceCheck.threshold == 84)
        #expect(invocation(defaultAllowance: 200).nearAllowanceCheck.threshold == 140)
        #expect(invocation(defaultAllowance: 0).nearAllowanceCheck.threshold == nil)
    }
}
