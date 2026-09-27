//
//  XcresultTestCounts.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run summary's pass / fail / skip / expected-failure counts, taken from the lane's `.xcresult`
//  (TC-106) — one per `Test Case` node, by its final `result`. xcsift's parse of the raw log proved wrong
//  in both directions (TC-82's phantom failure, TC-104's expected failure counted as failed on a green
//  run), so these are what the summary prints whenever the bundle could be read.
//
//  Counting final results equals `xcresulttool get test-results summary`'s TOP-LEVEL `passedTests`,
//  `failedTests`, `skippedTests` and `expectedFailures` — checked on 28 real bundles and two scratch
//  probes on 2026-09-27. The per-configuration counts in that document can differ (a parameterized Swift
//  Testing test with one passing argument adds a pass there), so they are not the reference.
//
//  A retried test counts once, by its final result; an `Expected Failure` is NOT a failure. A result
//  string none of the four (a future Xcode's) is counted in ``other`` rather than dropped. Pure.
//

import Foundation

public struct XcresultTestCounts: Sendable, Equatable {
    public let passed: Int
    public let failed: Int
    public let skipped: Int
    public let expectedFailures: Int
    /// Tests whose final result is none of the four known strings.
    public let other: Int

    /// Every test case counted.
    public var total: Int {
        passed + failed + skipped + expectedFailures + other
    }

    public init(_ testCases: XcresultTestCases) {
        var passed = 0
        var failed = 0
        var skipped = 0
        var expectedFailures = 0
        var other = 0
        for testCase in testCases.all {
            switch testCase.result {
            case XcresultTestCase.passedResult:
                passed += 1
            case XcresultTestCase.failedResult:
                failed += 1
            case XcresultTestCase.skippedResult:
                skipped += 1
            case XcresultTestCase.expectedFailureResult:
                expectedFailures += 1
            default:
                other += 1
            }
        }
        self.passed = passed
        self.failed = failed
        self.skipped = skipped
        self.expectedFailures = expectedFailures
        self.other = other
    }
}
