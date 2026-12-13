//
//  TestLaneTimingTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("TestLaneTiming")
struct TestLaneTimingTests {
    @Test("The line names the lane and platform and states tests, wall and the difference")
    func formatsLine() {
        // Given: a lane whose tests took 18.335 s inside a 312.44 s invocation.
        let timing = TestLaneTiming(label: "Unit-macOS", platform: "macos", testTime: 18.335, wallTime: 312.44)

        // When/Then:the difference is wall minus tests, and every figure has one decimal.
        #expect(timing.outsideTests == 312.44 - 18.335)
        #expect(timing.line == "Unit-macOS · macos · tests 18.3 s · wall 312.4 s · outside tests 294.1 s")
    }

    @Test("Test time above the wall is reported as a negative difference, not clamped")
    func negativeDifferenceIsKept() {
        // Given: bundles that ran concurrently, so their summed test time exceeds the wall.
        let timing = TestLaneTiming(label: "Unit", platform: "ios", testTime: 130, wallTime: 100)

        // When/Then:the arithmetic is plain, so the line says the tests overlapped.
        #expect(timing.outsideTests == -30)
        #expect(timing.figures == "tests 130.0 s · wall 100.0 s · outside tests -30.0 s")
    }

    @Test("An unknown test time says so instead of inventing a number")
    func unknownTestTime() {
        // Given: a lane with no readable `.xcresult` and no xcsift `test_time` (stopped before any test).
        let timing = TestLaneTiming(label: "Accessibility",
                                    platform: "ios",
                                    xcresultTestTime: nil,
                                    xcsiftTestTime: nil,
                                    wallTime: 61)

        // When/Then:no difference can be computed, no source is claimed, and the line states both gaps.
        #expect(timing.outsideTests == nil)
        #expect(timing.testTimeSource == nil)
        #expect(timing.line == "Accessibility · ios · tests n/a (no .xcresult test time, and xcsift reported no test_time)"
            + " · wall 61.0 s · outside tests n/a")
    }

    @Test("The .xcresult's test time wins over xcsift's and is printed unmarked")
    func xcresultWins() {
        // Given: both sources reported — the bundle's testing span and xcsift's summed test runs.
        let timing = TestLaneTiming(label: "Unit-macOS",
                                    platform: "macos",
                                    xcresultTestTime: 39.46,
                                    xcsiftTestTime: 18.8,
                                    wallTime: 83.8)

        // When/Then:the bundle's number is used, and the difference is taken from it.
        #expect(timing.testTimeSource == .xcresult)
        #expect(timing.figures == "tests 39.5 s · wall 83.8 s · outside tests 44.3 s")
    }

    @Test("Without an .xcresult time, xcsift's test_time is the fallback and the line names it")
    func xcsiftFallback() {
        // Given: an unreadable bundle, and an xcsift `test_time`.
        let timing = TestLaneTiming(label: "Unit",
                                    platform: "ios",
                                    xcresultTestTime: nil,
                                    xcsiftTestTime: 18.8,
                                    wallTime: 120)

        // When/Then:the fallback's number is used and its source is stated on the line.
        #expect(timing.testTimeSource == .xcsift)
        #expect(timing.figures == "tests 18.8 s (xcsift test_time) · wall 120.0 s · outside tests 101.2 s")
    }

    @Test("The unlabelled full-workspace run is named, never an empty field")
    func unlabelledRun() {
        // Given/When: the run with no `--label`.
        let timing = TestLaneTiming(label: "", platform: "ios", testTime: 1, wallTime: 2)

        // Then: the line opens with a readable name.
        #expect(timing.line.hasPrefix("(unlabelled) · ios · "))
    }
}
