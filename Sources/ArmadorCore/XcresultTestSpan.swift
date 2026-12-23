//
//  XcresultTestSpan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// How long a lane's tests took, read from its `.xcresult` — the test-time half of the timing line
/// (``TestLaneTiming``). Pure; the `xcresulttool` call is the executable's `XcresultTestSpanPass`.
///
/// Read from the action log, because `get test-results summary`'s start and finish bound the whole
/// action, build included, and `get test-results tests` gives only per-test durations. Each test-plan
/// configuration's section runs from the first bundle's launch to the last one's end.
public enum XcresultTestSpan {
    /// The action-log section type whose duration is the tests' span.
    public static let testingSectionDomainType = "Xcode.IDEActivityLogDomainType.TestLogConfigurationGroup"

    /// `xcrun` arguments that print the bundle's action log as JSON; empty, nothing to run, when `mode`
    /// executes no test: that run's bundle has no action log, and asking for it prints an error on the
    /// console.
    public static func xcrunArguments(bundle: URL, mode: TestBuildMode) -> [String] {
        guard mode.runsTests else {
            return []
        }
        return ["xcresulttool", "get", "log", "--type", "action", "--path", bundle.path]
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
