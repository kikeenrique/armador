//
//  TestRunBuildErrors.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The run summary's Build errors section: xcsift's `errors[]` from the raw log, for a run whose build
/// failed.
///
/// xcsift lists every `error:` line, test assertions included, so two guards keep the section to the
/// build. The bundle decides whether the build failed: one that records a test compiled, and then there
/// is no section; an unreadable one cannot say, so the section shows, labelled ``unreadableBundleNote``.
/// And an entry that is a test issue is dropped — XCTest's issue prefix, which XCTest prints for every
/// issue and no compiler diagnostic starts with, or a failure message already listed.
public struct TestRunBuildErrors: Sendable, Equatable {
    /// How the section is marked when the bundle could not say whether the build failed.
    public static let unreadableBundleNote = "result bundle unreadable, so the failed build is inferred from the log"

    /// How the section is marked when the bundle confirms the build failed.
    public static let noTestsNote = "the result bundle records no test, so the build failed"

    /// The lane's test cases, or `nil` when the `.xcresult` could not be read.
    public let bundle: XcresultTestCases?
    /// xcsift's document — the source of the errors.
    public let report: XcsiftTestReport?
    /// Stripped from file paths so a location reads `Projects/…:42`.
    public let repositoryRoot: String

    /// `true` when the bundle records at least one test: the build compiled and the tests ran.
    public var bundleShowsBuildSucceeded: Bool {
        !(bundle?.all.isEmpty ?? true)
    }

    /// The errors the section lists — none for a build the bundle shows succeeded, and never a test issue.
    public var errors: [XcsiftTestReport.BuildError] {
        guard !bundleShowsBuildSucceeded, let report else {
            return []
        }
        return report.buildErrors.filter { !isTestIssue($0.message ?? "") }
    }

    /// ``errors`` as the run's record carries them, with repository-relative paths.
    public var recordErrors: [TestRunRecord.BuildError] {
        errors.map { error in
            TestRunRecord.BuildError(message: error.message ?? "",
                                     file: TestRunSummary.relativePath(error.file, repositoryRoot: repositoryRoot),
                                     line: error.line)
        }
    }

    /// The Markdown section — empty when there is nothing to list. Rendered by the record's renderer
    /// (``TestRunRecord/markdown``).
    public var lines: [String] {
        TestRunRecord.buildErrorLines(recordErrors, source: bundle == nil ? .log : .bundle)
    }

    /// The failure messages the bundle and xcsift's `failed_tests` list.
    var knownFailureMessages: [String] {
        let fromBundle = bundle?.all.flatMap { $0.failureMessages.map(\.message) } ?? []
        let fromLog = report?.failedTests.compactMap(\.message) ?? []
        return fromBundle + fromLog
    }

    public init(bundle: XcresultTestCases?, report: XcsiftTestReport?, repositoryRoot: String) {
        self.bundle = bundle
        self.report = report
        self.repositoryRoot = repositoryRoot
    }

    /// `-[Module.Class testMethod] : message` — XCTest's issue-report prefix: a bracketed class and method
    /// separated by one space, then ` : `.
    static func hasXCTestIssueShape(_ message: String) -> Bool {
        guard message.hasPrefix("-["), let close = message.range(of: "] : ") else {
            return false
        }
        let selector = message[message.index(message.startIndex, offsetBy: 2) ..< close.lowerBound]
        let parts = selector.split(separator: " ", omittingEmptySubsequences: false)
        return parts.count == 2 && parts.allSatisfy { !$0.isEmpty && !$0.contains("\n") }
    }

    /// An `errors[]` message that is a test issue: XCTest's shape, or a failure message already listed.
    func isTestIssue(_ message: String) -> Bool {
        Self.hasXCTestIssueShape(message) || knownFailureMessages.contains { known in
            !known.isEmpty && (message == known || message.hasSuffix(" : " + known))
        }
    }
}
