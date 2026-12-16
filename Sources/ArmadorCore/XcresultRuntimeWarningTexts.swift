//
//  XcresultRuntimeWarningTexts.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where the texts of a test's grouped runtime warnings are, when the test tree gives its
/// "Multiple Runtime Warnings" node no children (``XcresultTestCase/unlistedRuntimeWarningGroups``).
///
/// Neither document names them for the test alone: `get test-results summary` lists every runtime
/// warning of the bundle (`runtimeWarnings[].message`) without saying which test recorded it, and
/// `get test-results activities --test-id <id>` holds each one as an activity titled with its text,
/// among the test's other activities and with nothing else to mark it. A title of the test's
/// activities that is one of the bundle's runtime-warning messages is one of the test's warnings. So
/// the read costs one summary call per bundle and one activities call per test that groups them. Pure;
/// the calls are the executable's `XcresultTestCasesPass`.
public enum XcresultRuntimeWarningTexts {
    /// `xcrun` arguments that print the bundle's summary as compact JSON.
    public static func summaryArguments(bundle: URL) -> [String] {
        ["xcresulttool", "get", "test-results", "summary", "--compact", "--path", bundle.path]
    }

    /// `xcrun` arguments that print one test's activity trees as compact JSON.
    public static func activitiesArguments(bundle: URL, testIdentifier: String) -> [String] {
        [
            "xcresulttool",
            "get",
            "test-results",
            "activities",
            "--test-id",
            testIdentifier,
            "--compact",
            "--path",
            bundle.path
        ]
    }

    /// The messages of the summary's `runtimeWarnings`; empty when it has none or the JSON is not a
    /// summary.
    public static func bundleMessages(summaryJSON data: Data) -> Set<String> {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let warnings = root["runtimeWarnings"] as? [[String: Any]] else {
            return []
        }
        return Set(warnings.compactMap { $0["message"] as? String })
    }

    /// The titles of the test's activities, at any depth and in order, that are among `bundleMessages`,
    /// each once; empty when none is or the JSON is not an activities document.
    public static func testMessages(activitiesJSON data: Data, bundleMessages: Set<String>) -> [String] {
        guard !bundleMessages.isEmpty,
              let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let runs = root["testRuns"] as? [[String: Any]] else {
            return []
        }
        var found: [String] = []
        collect(runs.flatMap { $0["activities"] as? [[String: Any]] ?? [] }, bundleMessages: bundleMessages, into: &found)
        return found
    }

    static func collect(_ activities: [[String: Any]], bundleMessages: Set<String>, into found: inout [String]) {
        for activity in activities {
            if let title = activity["title"] as? String, bundleMessages.contains(title), !found.contains(title) {
                found.append(title)
            }
            collect(activity["childActivities"] as? [[String: Any]] ?? [], bundleMessages: bundleMessages, into: &found)
        }
    }
}
