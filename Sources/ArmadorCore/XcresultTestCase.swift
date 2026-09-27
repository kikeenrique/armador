//
//  XcresultTestCase.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One `Test Case` node of `xcresulttool get test-results tests` (TC-104): the test's identity, its
//  final result and the result of every attempt the bundle recorded. Parsed by ``XcresultTestCases``.
//
//  What an attempt looks like in the bundle, measured with the pinned Xcode on 2026-09-27:
//  - A test that ran ONCE has no attempt children at all — only its final `result` (`Passed`,
//    `Failed`, `Expected Failure`, `Skipped`). An `XCTExpectFailure` block shows as an `Expected
//    Failure` child node and the final result `Expected Failure`, still one attempt — this repo's
//    `TestResults-UITests-3D.xcresult`, `testCascadeSelectionShowsDetail`.
//  - A test that ran more than once carries one `Repetition` child per attempt, each with its own
//    `result`. Under `-retry-tests-on-failure` they are named `First Run`, `Retry 1`, … and the test's
//    `details` reads `⚠️ Passed after 1 retry` (a scratch package with a fail-once test, run by the
//    pinned `xcodebuild`); under `-test-iterations N` they are `Repetition 1` … `Repetition N` (the
//    `TestResults-TC89-*.xcresult` bundles). Both shapes are read the same way here.
//
//  What the run summary reads for its counts and Failed table (TC-106), same scratch package: the final
//  `result` is one of `Passed`, `Failed`, `Skipped` (an `XCTSkip` or a `.disabled` Swift Testing test,
//  with a `Skip Message` child) or `Expected Failure` (an `XCTExpectFailure` block or `withKnownIssue`,
//  with an `Expected Failure` child whose `name` is the reason); `durationInSeconds` is the test's
//  duration (absent on a disabled Swift Testing test — the `duration` string beside it is
//  locale-formatted, `0,58s`, so it is not read); `Failure Message` children carry the failures.
//  Counting final results reproduces `get test-results summary`'s top-level counts on every readable
//  bundle this repo's `build/` held that day (28, unit, snapshot, UI and live lanes) and on two scratch
//  probes (``XcresultTestCounts``).
//

import Foundation

public struct XcresultTestCase: Sendable, Equatable {
    /// The `result` string xcresulttool uses for a failed test or attempt.
    public static let failedResult = "Failed"
    /// The `result` string for a passed test.
    public static let passedResult = "Passed"
    /// The `result` string for a skipped test (`XCTSkip`, a disabled Swift Testing test).
    public static let skippedResult = "Skipped"
    /// The `result` string for an `XCTExpectFailure` / `withKnownIssue` test — NOT a failure.
    public static let expectedFailureResult = "Expected Failure"

    /// `test://com.apple.xcode/<Project>/<Target>/<Class>/<method>`.
    public let identifierURL: String
    /// `<Class>/<method>()`.
    public let identifier: String
    /// `<method>()` for XCTest.
    public let name: String
    /// The final result.
    public let result: String
    /// One entry per `Repetition` child, in order; empty for a test that ran once.
    public let attemptResults: [String]
    /// Whether the test sits under a `UI test bundle` node (the only tests that can record a TC-89
    /// re-press activity).
    public let isUITest: Bool
    /// `durationInSeconds`, or `nil` when the bundle recorded none (a disabled Swift Testing test).
    public let duration: TimeInterval?
    /// Every distinct `Failure Message` under the test, attempts and arguments included, in order.
    public let failureMessages: [XcresultFailureMessage]
    /// The reason of every distinct `Expected Failure` under the test, in order.
    public let expectedFailureReasons: [String]

    /// Flaky in the bundle's own words: more than one attempt, at least one of them `Failed` and at
    /// least one not (`Passed`, `Expected Failure`). A single attempt is never flaky, whatever it
    /// recorded — that is the expected-failure case xcsift misreads (TC-104) — and a test whose every
    /// attempt failed is a failed test, not a flaky one.
    public var isFlaky: Bool {
        attemptResults.count > 1
            && attemptResults.contains(Self.failedResult)
            && attemptResults.contains { $0 != Self.failedResult }
    }

    /// `Target.Class method` — xcsift's spelling of an XCTest name, built from the identifier URL.
    /// Falls back to ``identifier`` when the URL has fewer than three path components.
    public var displayName: String {
        let parts = urlPathComponents
        guard parts.count >= 3, let method = parts.last else {
            return identifier
        }
        return "\(parts[0]).\(parts[parts.count - 2]) \(method)"
    }

    /// Every spelling an xcsift `flaky_tests` entry may use for this test: `Target.Class method`,
    /// `Class method`, and the bare name with and without its `()`.
    public var matchKeys: Set<String> {
        var keys: Set<String> = [displayName, name, Self.droppingParentheses(name)]
        let identifierParts = identifier.split(separator: "/").map(String.init)
        if identifierParts.count >= 2 {
            let method = Self.droppingParentheses(identifierParts[identifierParts.count - 1])
            keys.insert("\(identifierParts[identifierParts.count - 2]) \(method)")
        }
        return keys.filter { !$0.isEmpty }
    }

    /// The URL's path after the project component: `[Target, Class, method]`.
    var urlPathComponents: [String] {
        guard let range = identifierURL.range(of: "://") else {
            return []
        }
        let path = identifierURL[range.upperBound...]
            .split(separator: "/")
            .map { String($0).removingPercentEncoding ?? String($0) }
        // Drop the host (`com.apple.xcode`) and the project.
        return Array(path.dropFirst(2))
    }

    public init(identifierURL: String,
                identifier: String,
                name: String,
                result: String,
                attemptResults: [String] = [],
                isUITest: Bool = false,
                duration: TimeInterval? = nil,
                failureMessages: [XcresultFailureMessage] = [],
                expectedFailureReasons: [String] = []) {
        self.identifierURL = identifierURL
        self.identifier = identifier
        self.name = name
        self.result = result
        self.attemptResults = attemptResults
        self.isUITest = isUITest
        self.duration = duration
        self.failureMessages = failureMessages
        self.expectedFailureReasons = expectedFailureReasons
    }

    static func droppingParentheses(_ text: String) -> String {
        text.hasSuffix("()") ? String(text.dropLast(2)) : text
    }
}
