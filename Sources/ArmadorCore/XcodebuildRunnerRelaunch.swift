//
//  XcodebuildRunnerRelaunch.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// How many times xcodebuild relaunched the test runner, read from the run's raw log.
///
/// When the runner exits unexpectedly (a crash, a test timeout, or a UI automation failure), xcodebuild
/// prints ``marker``, starts a new runner and runs the remaining tests again, so the log holds the old
/// process's results beside the new ones and a log parser counts both. The result bundle counts each
/// test once (`reference/gotchas.md` § *UI tests written with Swift Testing*). Pure.
public enum XcodebuildRunnerRelaunch {
    /// The line xcodebuild prints at each relaunch.
    public static let marker = "Restarting after unexpected exit, crash, or test timeout"

    /// The number of lines of `log` that carry ``marker``.
    public static func count(inLog log: String) -> Int {
        log.split(whereSeparator: \.isNewline).count { $0.contains(marker) }
    }
}
