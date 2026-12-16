//
//  XcresultTestCasesPass.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore

/// `armador test`'s read of the lane's `.xcresult` test tree, for the flaky reconciliation and the run
/// summary's counts and Failed table; the parse is `XcresultTestCases`.
///
/// Best-effort and bounded: any failure is `nil`, and the summary falls back to xcsift's figures,
/// marked as such. It never throws, so it cannot change a lane's exit code; on Linux there is nothing
/// to read.
enum XcresultTestCasesPass {
    /// How long the read may take; it bounds only a pathological case.
    static let timeoutSeconds: TimeInterval = 30
    /// The most tests whose grouped runtime warnings get a read of their own, one call each.
    static let groupedWarningReadLimit = 20

    /// Every test case in the bundle, or `nil` when the bundle gave none.
    static func read(bundle: URL) async -> XcresultTestCases? {
        #if canImport(Darwin)
            guard FileManager.default.fileExists(atPath: bundle.path) else {
                return nil
            }
            guard let json = try? await Shell.run("xcrun",
                                                  XcresultTestCases.xcrunArguments(bundle: bundle),
                                                  echo: false,
                                                  stream: false,
                                                  mergeStandardError: false,
                                                  timeout: timeoutSeconds) else {
                return nil
            }
            guard let cases = XcresultTestCases(testsJSON: Data(json.utf8)) else {
                return nil
            }
            return await listingGroupedWarnings(cases, bundle: bundle)
        #else
            return nil
        #endif
    }

    #if canImport(Darwin)
        /// `cases` with the texts of the runtime warnings the tree grouped without listing, read through
        /// ``XcresultRuntimeWarningTexts``: one summary call, then one activities call per such test, at
        /// most ``groupedWarningReadLimit``. A test left unread, or whose read finds nothing, keeps its
        /// group as "several runtime warnings" and the count stays a lower bound.
        static func listingGroupedWarnings(_ cases: XcresultTestCases, bundle: URL) async -> XcresultTestCases {
            let tests = cases.unlistedRuntimeWarningTests.prefix(groupedWarningReadLimit)
            guard !tests.isEmpty,
                  let summary = try? await run(XcresultRuntimeWarningTexts.summaryArguments(bundle: bundle)) else {
                return cases
            }
            let messages = XcresultRuntimeWarningTexts.bundleMessages(summaryJSON: Data(summary.utf8))
            guard !messages.isEmpty else {
                return cases
            }
            var texts: [String: [String]] = [:]
            for test in tests {
                let arguments = XcresultRuntimeWarningTexts.activitiesArguments(bundle: bundle, testIdentifier: test)
                if let activities = try? await run(arguments) {
                    texts[test] = XcresultRuntimeWarningTexts.testMessages(activitiesJSON: Data(activities.utf8),
                                                                           bundleMessages: messages)
                }
            }
            return cases.listingRuntimeWarnings(texts)
        }

        /// One bounded, silent `xcrun` read.
        private static func run(_ arguments: [String]) async throws -> String {
            try await Shell.run(
                "xcrun",
                arguments,
                echo: false,
                stream: false,
                mergeStandardError: false,
                timeout: timeoutSeconds
            )
        }
    #endif
}
