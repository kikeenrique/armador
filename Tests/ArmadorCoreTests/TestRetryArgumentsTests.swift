//
//  TestRetryArgumentsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("TestRetryArguments")
struct TestRetryArgumentsTests {
    @Test("each flag that repeats or retries tests is refused, with its value when it takes one",
          arguments: [
              (["-retry-tests-on-failure"], "-retry-tests-on-failure"),
              (["-run-tests-until-failure"], "-run-tests-until-failure"),
              (["-test-iterations", "3"], "-test-iterations 3"),
              (["-test-repetition-relaunch-enabled", "YES"], "-test-repetition-relaunch-enabled YES"),
              (["--retry-tests-on-failure"], "--retry-tests-on-failure"),
              (["-test-iterations=5"], "-test-iterations=5")
          ])
    func refusesRetryFlag(flag: [String], named: String) throws {
        // Given: a test plan line that also forwards one retry or repetition flag.
        let arguments = ["-testPlan", "Logic"] + flag + ["-only-testing:FeatureTests"]

        // When: the forwarded arguments are judged.
        let refusal = try #require(TestRetryArguments.refusal(arguments: arguments))

        // Then: the run is refused, naming the flag as typed and the rule it breaks.
        #expect(TestRetryArguments.found(in: arguments) == [named])
        #expect(refusal.hasPrefix(named))
        #expect(refusal.contains("wow.md § Tests"))
    }

    @Test("several retry flags are all named, in the order typed")
    func namesEveryFlag() {
        // Given: a retry with a maximum count.
        let arguments = ["-retry-tests-on-failure", "-test-iterations", "4", "-testPlan", "UITests"]

        // When/Then: both flags are found, the count kept with its flag and the plan left out.
        #expect(TestRetryArguments.found(in: arguments) == ["-retry-tests-on-failure", "-test-iterations 4"])
    }

    @Test("a line with no retry flag is not refused",
          arguments: [
              [],
              ["-testPlan", "UITests", "-only-testing:ApplicationUITests/AppLaunchUITests"],
              ["-testPlan", "Logic", "-skip-testing:FeatureTests", "-only-test-configuration", "Default"]
          ])
    func acceptsLineWithoutRetry(arguments: [String]) {
        // Given/When: an ordinary forwarded line.
        let refusal = TestRetryArguments.refusal(arguments: arguments)

        // Then: nothing is refused.
        #expect(refusal == nil)
    }

    @Test("a value-taking flag at the end of the line is named alone")
    func valueFlagWithoutValue() {
        // Given: a count flag with no value after it, or another flag after it.
        let trailing = ["-testPlan", "Logic", "-test-iterations"]
        let followed = ["-test-iterations", "-testPlan", "Logic"]

        // When/Then: the flag is still found, and the next flag is not taken as its value.
        #expect(TestRetryArguments.found(in: trailing) == ["-test-iterations"])
        #expect(TestRetryArguments.found(in: followed) == ["-test-iterations"])
    }
}
