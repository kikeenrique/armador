//
//  XcresultTestCounts.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The run summary's pass / fail / skip / expected-failure counts, one per `Test Case` node of the
/// lane's `.xcresult` by its final `result` — preferred over xcsift's parse of the raw log, which can
/// miscount in both directions.
///
/// They equal `get test-results summary`'s top-level counts, not its per-configuration ones (a
/// parameterized test with one passing argument adds a pass there). A retried test counts once; an
/// `Expected Failure` is not a failure; an unknown result string is counted in ``other``, not dropped.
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
