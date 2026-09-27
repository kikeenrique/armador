//
//  XcresultTestSpan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  How long a lane's tests took, read from its `.xcresult` (TC-75 gap 4): the test-time half of the
//  timing line (``TestLaneTiming``). Parsing is pure; the Darwin-only `xcresulttool` call lives in the
//  executable (`XcresultTestSpanPass`).
//
//  Why the ACTION LOG and not `xcresulttool get test-results summary`: measured on this repo's
//  `TestResults-Unit-macOS.xcresult`, the summary's `startTime`/`finishTime` bound the whole "Testing
//  workspace …" action, build included — 80.4 s, with the first test bundle starting 43 s after
//  `startTime` — so `finish − start` would call almost the whole wall "tests". The summary exposes no
//  other duration, and `get test-results tests` has per-test durations only (a serial sum, not the
//  span). `xcresulttool get log --type action` does carry the span: its top-level sections include one
//  `Xcode.IDEActivityLogDomainType.TestLogConfigurationGroup` per test-plan configuration ("Testing
//  Configuration 1"), whose `duration` runs from the first bundle's launch to the last one's end. On
//  that bundle it was 39.4 s, starting 2.7 s before the log's first `Test Suite 'All tests' started`.
//  The same shape was found on the iOS, visionOS, Snapshot and macOS UITests bundles in `build/`.
//

import Foundation

public enum XcresultTestSpan {
    /// The action-log section type whose duration is the tests' span.
    public static let testingSectionDomainType = "Xcode.IDEActivityLogDomainType.TestLogConfigurationGroup"

    /// `xcrun` arguments that print the bundle's action log as JSON.
    public static func xcrunArguments(bundle: URL) -> [String] {
        ["xcresulttool", "get", "log", "--type", "action", "--path", bundle.path]
    }

    /// The summed `duration` of the action log's top-level testing sections, or `nil` when the JSON is
    /// unreadable or carries no such section (a run that never reached a test).
    public static func seconds(fromActionLogJSON data: Data) -> TimeInterval? {
        guard let object = try? JSONSerialization.jsonObject(with: data),
              let root = object as? [String: Any],
              let sections = root["subsections"] as? [[String: Any]] else {
            return nil
        }
        let durations = sections
            .filter { $0["domainType"] as? String == testingSectionDomainType }
            .compactMap { $0["duration"] as? Double }
        guard !durations.isEmpty else {
            return nil
        }
        return durations.reduce(0, +)
    }
}
