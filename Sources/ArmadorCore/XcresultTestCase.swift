//
//  XcresultTestCase.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One `Test Case` node of `xcresulttool get test-results tests`: the test's identity, its final
/// result and the result of every attempt the bundle recorded. Parsed by ``XcresultTestCases``.
///
/// A test that ran once has no attempt children, only its final `result`; an `XCTExpectFailure`
/// block is still one attempt, with an `Expected Failure` child. A test that ran more than once has a
/// `Repetition` child per attempt — `First Run`, `Retry 1`, … under `-retry-tests-on-failure`,
/// `Repetition 1…N` under `-test-iterations` — and both shapes read the same. `durationInSeconds` is
/// read, never the locale-formatted `duration` string beside it.
public struct XcresultTestCase: Sendable, Equatable {
    /// The `result` string xcresulttool uses for a failed test or attempt.
    public static let failedResult = "Failed"
    /// The `result` string for a passed test.
    public static let passedResult = "Passed"
    /// The `result` string for a skipped test (`XCTSkip`, a disabled Swift Testing test).
    public static let skippedResult = "Skipped"
    /// The `result` string for an `XCTExpectFailure` / `withKnownIssue` test — NOT a failure.
    public static let expectedFailureResult = "Expected Failure"
    /// The text that stands in for a group of runtime warnings no read could list.
    public static let unlistedRuntimeWarningsMessage = "several runtime warnings (the result bundle does not list them here)"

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
    /// `durationInSeconds`, or `nil` when the bundle recorded none (a disabled Swift Testing test).
    public let duration: TimeInterval?
    /// Every distinct `Failure Message` under the test, attempts and arguments included, in order.
    public let failureMessages: [XcresultFailureMessage]
    /// The reason of every distinct `Expected Failure` under the test, in order.
    public let expectedFailureReasons: [String]
    /// Every distinct runtime warning under the test, in order: a `Runtime Warning` node's own, or its
    /// children's when it groups several (`XcresultTestCases.runtimeWarnings(_:)`).
    public let runtimeWarnings: [XcresultFailureMessage]
    /// How many "Multiple Runtime Warnings" nodes under the test came with no children, so the tree does
    /// not say which warnings they group; each stands for at least two.
    public let unlistedRuntimeWarningGroups: Int

    /// The issues a test that passed still recorded: its runtime warnings, one
    /// ``unlistedRuntimeWarningsMessage`` per group left unlisted, then any failure message when no
    /// attempt failed — the bundle's shape for a warning-severity issue, such as an assertion of the
    /// other test framework. Empty for any other result, and for a test a retry rescued, whose messages
    /// belong to its failed attempt.
    public var warningsOnPass: [XcresultFailureMessage] {
        guard result == Self.passedResult else {
            return []
        }
        let failedAttempt = attemptResults.contains(Self.failedResult)
        let unlisted = Array(repeating: XcresultFailureMessage(message: Self.unlistedRuntimeWarningsMessage),
                             count: unlistedRuntimeWarningGroups)
        return runtimeWarnings + unlisted + (failedAttempt ? [] : failureMessages.filter { !runtimeWarnings.contains($0) })
    }

    /// Flaky in the bundle's own words: more than one attempt, at least one of them `Failed` and at
    /// least one not (`Passed`, `Expected Failure`). A single attempt is never flaky, whatever it
    /// recorded — the expected-failure case xcsift misreads — and a test whose every attempt failed is
    /// a failed test, not a flaky one.
    public var isFlaky: Bool {
        attemptResults.count > 1
            && attemptResults.contains(Self.failedResult)
            && attemptResults.contains { $0 != Self.failedResult }
    }

    /// Whether this failed entry is a test runner that could not be installed or launched, not a test: the
    /// bundle names it `<Target>-Runner encountered an error`, or gives the failure as its message.
    public var isRunnerError: Bool {
        guard result == Self.failedResult else {
            return false
        }
        return displayName.hasSuffix("-Runner encountered an error")
            || failureMessages.contains { $0.message.contains("Failed to install or launch the test runner") }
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
                duration: TimeInterval? = nil,
                failureMessages: [XcresultFailureMessage] = [],
                expectedFailureReasons: [String] = [],
                runtimeWarnings: [XcresultFailureMessage] = [],
                unlistedRuntimeWarningGroups: Int = 0) {
        self.identifierURL = identifierURL
        self.identifier = identifier
        self.name = name
        self.result = result
        self.attemptResults = attemptResults
        self.duration = duration
        self.failureMessages = failureMessages
        self.expectedFailureReasons = expectedFailureReasons
        self.runtimeWarnings = runtimeWarnings
        self.unlistedRuntimeWarningGroups = unlistedRuntimeWarningGroups
    }

    static func droppingParentheses(_ text: String) -> String {
        text.hasSuffix("()") ? String(text.dropLast(2)) : text
    }

    /// The test with `texts`, read outside the test tree, as its grouped runtime warnings: each text
    /// once, after the warnings the tree listed, and no group left unlisted. The test as it is when
    /// `texts` is empty, since then nothing was found to replace the groups with.
    public func listingRuntimeWarnings(_ texts: [String]) -> XcresultTestCase {
        guard !texts.isEmpty else {
            return self
        }
        var warnings = runtimeWarnings
        for text in texts where !warnings.contains(XcresultFailureMessage(message: text)) {
            warnings.append(XcresultFailureMessage(message: text))
        }
        return XcresultTestCase(identifierURL: identifierURL,
                                identifier: identifier,
                                name: name,
                                result: result,
                                attemptResults: attemptResults,
                                duration: duration,
                                failureMessages: failureMessages,
                                expectedFailureReasons: expectedFailureReasons,
                                runtimeWarnings: warnings)
    }
}
