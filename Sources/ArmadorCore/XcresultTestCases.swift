//
//  XcresultTestCases.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The parse of `xcrun xcresulttool get test-results tests` into ``XcresultTestCase`` values (TC-104),
//  wrapped so "no bundle" (`nil`) and "a bundle with no tests" (empty) stay distinct:
//  the bundle's own record of which tests ran more than once, which the run summary uses to check
//  xcsift's `flaky_tests` (``FlakyTestReconciliation``) and which lists the UI tests the TC-89
//  re-press scan asks for activities (``RePressActivities``). The same one read gives the run summary
//  its counts (``XcresultTestCounts``) and its Failed and Expected-failures tables — each test's final
//  result, duration, failure messages with their locations and expected-failure reasons (TC-106).
//  Pure; the Darwin-only call lives in the executable (`XcresultTestCasesPass`).
//
//  The document is a tree: `testNodes` → `Test Plan` → `UI test bundle` / `Unit test bundle` →
//  `Test Suite` (possibly nested) → `Test Case` → `Repetition` / message nodes. Measured on this repo's
//  UI, unit and TC-89 bundles with the pinned Xcode, 2026-09-27; the read took 0.06 s on a UI lane's
//  bundle and 1.7 s on the macOS unit lane's (~1.4 MB of JSON).
//

import Foundation

public struct XcresultTestCases: Sendable, Equatable {
    static let testCaseNodeType = "Test Case"
    static let repetitionNodeType = "Repetition"
    static let uiTestBundleNodeType = "UI test bundle"
    static let failureMessageNodeType = "Failure Message"
    static let expectedFailureNodeType = "Expected Failure"

    /// Every `Test Case` node in the document, in document order.
    public let all: [XcresultTestCase]

    public init(_ all: [XcresultTestCase]) {
        self.all = all
    }

    /// Parses the document, or `nil` when the JSON is not a test tree (unreadable, or another shape).
    public init?(testsJSON data: Data) {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let nodes = root["testNodes"] as? [[String: Any]] else {
            return nil
        }
        var cases: [XcresultTestCase] = []
        Self.collect(nodes, insideUITestBundle: false, into: &cases)
        all = cases
    }

    /// `xcrun` arguments that print the bundle's test tree as compact JSON.
    public static func xcrunArguments(bundle: URL) -> [String] {
        ["xcresulttool", "get", "test-results", "tests", "--compact", "--path", bundle.path]
    }

    static func collect(_ nodes: [[String: Any]], insideUITestBundle: Bool, into cases: inout [XcresultTestCase]) {
        for node in nodes {
            let type = node["nodeType"] as? String
            let children = node["children"] as? [[String: Any]] ?? []
            guard type == testCaseNodeType else {
                collect(children,
                        insideUITestBundle: insideUITestBundle || type == uiTestBundleNodeType,
                        into: &cases)
                continue
            }
            let attempts = children
                .filter { $0["nodeType"] as? String == repetitionNodeType }
                .compactMap { $0["result"] as? String }
            var failures: [XcresultFailureMessage] = []
            var reasons: [String] = []
            collectIssues(children, failures: &failures, expectedFailureReasons: &reasons)
            cases.append(XcresultTestCase(identifierURL: node["nodeIdentifierURL"] as? String ?? "",
                                          identifier: node["nodeIdentifier"] as? String ?? "",
                                          name: node["name"] as? String ?? "",
                                          result: node["result"] as? String ?? "",
                                          attemptResults: attempts,
                                          isUITest: insideUITestBundle,
                                          duration: node["durationInSeconds"] as? Double,
                                          failureMessages: failures,
                                          expectedFailureReasons: reasons))
        }
    }

    /// The `Failure Message` and `Expected Failure` nodes under one test case, at any depth — a retried
    /// test keeps them under its `Repetition` children, a parameterized Swift Testing test under its
    /// `Arguments` children. Duplicates (the same failure on every attempt) are kept once.
    static func collectIssues(_ nodes: [[String: Any]],
                              failures: inout [XcresultFailureMessage],
                              expectedFailureReasons: inout [String]) {
        for node in nodes {
            let name = node["name"] as? String ?? ""
            switch node["nodeType"] as? String {
            case failureMessageNodeType:
                let location = node["sourceLocation"] as? [String: Any]
                let failure = XcresultFailureMessage(message: name,
                                                     file: location?["filePath"] as? String,
                                                     line: location?["lineNumber"] as? Int)
                if !failures.contains(failure) {
                    failures.append(failure)
                }
            case expectedFailureNodeType:
                if !expectedFailureReasons.contains(name) {
                    expectedFailureReasons.append(name)
                }
            default:
                collectIssues(node["children"] as? [[String: Any]] ?? [],
                              failures: &failures,
                              expectedFailureReasons: &expectedFailureReasons)
            }
        }
    }
}
