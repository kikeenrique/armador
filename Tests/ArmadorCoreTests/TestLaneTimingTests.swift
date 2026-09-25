//
//  TestLaneTimingTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Testing

@Suite("TestLaneTiming")
struct TestLaneTimingTests {
    @Test("The line names the lane and platform and states tests, wall and the difference")
    func formatsLine() {
        // Given: a lane whose tests took 18.335 s inside a 312.44 s invocation.
        let timing = TestLaneTiming(label: "Unit-macOS", platform: "macos", testTime: 18.335, wallTime: 312.44)

        // When / Then: the difference is wall minus tests, and every figure has one decimal.
        #expect(timing.outsideTests == 312.44 - 18.335)
        #expect(timing.line == "Unit-macOS · macos · tests 18.3 s · wall 312.4 s · outside tests 294.1 s")
    }

    @Test("Test time above the wall is reported as a negative difference, not clamped")
    func negativeDifferenceIsKept() {
        // Given: bundles that ran concurrently, so their summed test time exceeds the wall.
        let timing = TestLaneTiming(label: "Unit", platform: "ios", testTime: 130, wallTime: 100)

        // When / Then: the arithmetic is plain, so the line says the tests overlapped.
        #expect(timing.outsideTests == -30)
        #expect(timing.figures == "tests 130.0 s · wall 100.0 s · outside tests -30.0 s")
    }

    @Test("An unknown test time says so instead of inventing a number")
    func unknownTestTime() {
        // Given: a lane xcsift reported no `test_time` for (clone-parallel, or killed before any test).
        let timing = TestLaneTiming(label: "Accessibility", platform: "ios", testTime: nil, wallTime: 61)

        // When / Then: no difference can be computed, and the line states both gaps.
        #expect(timing.outsideTests == nil)
        #expect(timing.line == "Accessibility · ios · tests n/a (xcsift reported no test_time) · wall 61.0 s · outside tests n/a")
    }

    @Test("The unlabelled full-workspace run is named, never an empty field")
    func unlabelledRun() {
        // Given / When: the run with no `--label`.
        let timing = TestLaneTiming(label: "", platform: "ios", testTime: 1, wallTime: 2)

        // Then: the line opens with a readable name.
        #expect(timing.line.hasPrefix("(unlabelled) · ios · "))
    }
}
