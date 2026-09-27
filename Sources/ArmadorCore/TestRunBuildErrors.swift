//
//  TestRunBuildErrors.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run summary's Build errors section: xcsift's `errors[]` from the raw log, shown only for a run whose
//  build failed. xcsift puts every `error:` line of the log in that list — a test assertion's too (a green
//  build with one failed UI test listed its `XCTAssertGreaterThan failed …` both as a failed test and as a
//  build error) — so two guards keep the section to the build:
//
//  1. The bundle decides whether the build failed. A `.xcresult` that records at least one test is a build
//     that compiled and ran, and then there is no section at all: whatever xcsift called an error is a test
//     issue (the Failed table has it) or a diagnostic that did not stop the build. A bundle with no tests is
//     a failed build, and the section is shown. An unreadable bundle cannot say, so the section is shown as
//     before, labelled ``unreadableBundleNote``.
//  2. Wherever the section is shown, an entry that is a test issue is dropped: one in XCTest's own
//     issue-report shape, `-[Module.Class testMethod] : message` — the shape XCTest prints for EVERY issue
//     (any `XCTAssert…`, `XCTFail`, a thrown error), so it does not depend on an assertion's name, and no
//     compiler or tool diagnostic starts with it — and one whose message is a failure message the bundle or
//     xcsift's `failed_tests` already lists (a shape this rule does not know yet). Swift Testing's
//     `recorded an issue` lines were not in xcsift's `errors[]` on the saved logs (measured 2026-09-27 on
//     a macOS probe lane with three of them), so the XCTest shape is the one observed.
//
//  Pure: every input is injected, and rendering never fails.
//

import Foundation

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

    /// The Markdown section — empty when there is nothing to list.
    public var lines: [String] {
        let errors = errors
        guard !errors.isEmpty else {
            return []
        }
        let shown = errors.prefix(TestRunSummary.buildErrorLimit)
        let rest = errors.count - shown.count
        let note = bundle == nil ? Self.unreadableBundleNote : Self.noTestsNote
        let heading = "**Build errors (\(errors.count))** — \(TestRunSummary.xcsiftSourceNote); \(note)"
        return [heading, "", "| Message | Location |", "|---|---|"]
            + shown.map { error in
                let place = TestRunSummary.location(file: error.file, line: error.line, repositoryRoot: repositoryRoot)
                return "| \(TestRunSummary.cell(error.message ?? "")) | \(TestRunSummary.cell(place)) |"
            }
            + (rest > 0 ? ["", "+\(rest) more — the full list is in the raw log"] : [])
            + [""]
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
