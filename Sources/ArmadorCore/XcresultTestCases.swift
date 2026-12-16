//
//  XcresultTestCases.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The parse of `xcrun xcresulttool get test-results tests` into ``XcresultTestCase`` values — the
/// one read behind the run summary's counts (``XcresultTestCounts``), its Failed and Expected-failures
/// tables and the flaky check (``FlakyTestReconciliation``).
///
/// Optional at the call site, so "no bundle" (`nil`) and "a bundle with no tests" (empty) stay
/// distinct. The document is a tree — `testNodes` → test plan → test bundle → `Test Suite` (possibly
/// nested) → `Test Case` → `Repetition` / message nodes. Pure; the call is the executable's
/// `XcresultTestCasesPass`.
public struct XcresultTestCases: Sendable, Equatable {
    static let testCaseNodeType = "Test Case"
    static let repetitionNodeType = "Repetition"
    static let failureMessageNodeType = "Failure Message"
    static let expectedFailureNodeType = "Expected Failure"
    static let runtimeWarningNodeType = "Runtime Warning"
    /// Child node types that carry no issue text of their own, so they never stand in for a warning.
    static let nonIssueNodeTypes: Set<String> = ["Source Code Reference", "Attachment", "Test Value"]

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
        Self.collect(nodes, into: &cases)
        all = cases
    }

    /// `xcrun` arguments that print the bundle's test tree as compact JSON.
    public static func xcrunArguments(bundle: URL) -> [String] {
        ["xcresulttool", "get", "test-results", "tests", "--compact", "--path", bundle.path]
    }

    static func collect(_ nodes: [[String: Any]], into cases: inout [XcresultTestCase]) {
        for node in nodes {
            let children = node["children"] as? [[String: Any]] ?? []
            guard node["nodeType"] as? String == testCaseNodeType else {
                collect(children, into: &cases)
                continue
            }
            let attempts = children
                .filter { $0["nodeType"] as? String == repetitionNodeType }
                .compactMap { $0["result"] as? String }
            var failures: [XcresultFailureMessage] = []
            var reasons: [String] = []
            var warnings: [XcresultFailureMessage] = []
            collectIssues(children, failures: &failures, expectedFailureReasons: &reasons, warnings: &warnings)
            cases.append(XcresultTestCase(identifierURL: node["nodeIdentifierURL"] as? String ?? "",
                                          identifier: node["nodeIdentifier"] as? String ?? "",
                                          name: node["name"] as? String ?? "",
                                          result: node["result"] as? String ?? "",
                                          attemptResults: attempts,
                                          duration: node["durationInSeconds"] as? Double,
                                          failureMessages: failures,
                                          expectedFailureReasons: reasons,
                                          runtimeWarnings: warnings))
        }
    }

    /// The `Failure Message` and `Expected Failure` nodes under one test case, at any depth — a retried
    /// test keeps them under its `Repetition` children, a parameterized Swift Testing test under its
    /// `Arguments` children. Duplicates (the same failure on every attempt) are kept once. A
    /// `Runtime Warning` node is collected the same way, apart from the failures.
    static func collectIssues(_ nodes: [[String: Any]],
                              failures: inout [XcresultFailureMessage],
                              expectedFailureReasons: inout [String],
                              warnings: inout [XcresultFailureMessage]) {
        for node in nodes {
            let name = node["name"] as? String ?? ""
            switch node["nodeType"] as? String {
            case failureMessageNodeType:
                let failure = issue(node, message: name)
                if !failures.contains(failure) {
                    failures.append(failure)
                }
            case runtimeWarningNodeType:
                for warning in runtimeWarnings(node) where !warnings.contains(warning) {
                    warnings.append(warning)
                }
            case expectedFailureNodeType:
                if !expectedFailureReasons.contains(name) {
                    expectedFailureReasons.append(name)
                }
            default:
                collectIssues(node["children"] as? [[String: Any]] ?? [],
                              failures: &failures,
                              expectedFailureReasons: &expectedFailureReasons,
                              warnings: &warnings)
            }
        }
    }

    /// The warnings one `Runtime Warning` node holds. A test that recorded several warnings gets one
    /// grouping node, named "Multiple Runtime Warnings", whose children carry the real texts: those are
    /// listed, each with its own location, and the grouping text is not. A node with no such child is a
    /// warning itself.
    static func runtimeWarnings(_ node: [String: Any]) -> [XcresultFailureMessage] {
        let children = (node["children"] as? [[String: Any]] ?? []).filter {
            !nonIssueNodeTypes.contains($0["nodeType"] as? String ?? "")
        }
        guard !children.isEmpty else {
            return [issue(node, message: node["name"] as? String ?? "")]
        }
        return children.flatMap(runtimeWarnings)
    }

    /// An issue node's text and its `sourceLocation`, when the bundle recorded one.
    static func issue(_ node: [String: Any], message: String) -> XcresultFailureMessage {
        let location = node["sourceLocation"] as? [String: Any]
        return XcresultFailureMessage(message: message,
                                      file: location?["filePath"] as? String,
                                      line: location?["lineNumber"] as? Int)
    }
}
