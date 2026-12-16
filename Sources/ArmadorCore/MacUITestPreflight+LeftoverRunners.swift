//
//  MacUITestPreflight+LeftoverRunners.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension MacUITestPreflight {
    /// How many left-over runners the stop line names before it counts the rest.
    static let leftoverRunnersNamed = 3

    /// The processes of `plan` that stop a macOS UI run: the UI-test runners a run of this checkout
    /// left running (`reference/gotchas.md` § *Every test of a macOS UI run fails to activate the app*).
    ///
    /// A runner is the main executable of a `<Target>-Runner.app` that `plan` selected because it runs
    /// from this checkout's build products. The rest of the plan's selection stays out on purpose: an
    /// `xcodebuild` naming the workspace may be a live run of another platform from the same checkout,
    /// a copy of the app the developer opened from the build products is ended by XCTest's own launch,
    /// and an app extension of a debug build can be started again by the system after any cleanup. A runner
    /// exists only while a UI run is under way, so one alive before this run starts is never this run's.
    static func leftoverRunners(in plan: LeftoverTestProcessPlan) -> [LeftoverTestProcess] {
        plan.selected.filter { $0.reason == .builtProduct && isRunnerExecutable($0.entry.command) }
    }

    /// Whether `command` starts a UI-test runner: an executable directly in the `Contents/MacOS/` of an
    /// app bundle named `<Target>-Runner.app`. Read from the command line rather than its first word,
    /// since `ps` does not quote a path that holds a space.
    static func isRunnerExecutable(_ command: String) -> Bool {
        let marker = "-Runner.app/Contents/MacOS/"
        guard let range = command.range(of: marker) else {
            return false
        }
        let name = command[range.upperBound...].prefix { $0 != " " }
        return !name.isEmpty && !name.contains("/")
    }

    /// The verdict on the runners ``leftoverRunners(in:)`` found: blocked, naming at most
    /// ``leftoverRunnersNamed`` of them by pid and name, when there is one; `nil` when there is none.
    static func leftoverVerdict(for runners: [LeftoverTestProcess]) -> MacUITestPreflightVerdict? {
        guard !runners.isEmpty else {
            return nil
        }
        var named = runners.prefix(leftoverRunnersNamed).map { "\($0.entry.executableName) (pid \($0.entry.pid))" }
        if runners.count > leftoverRunnersNamed {
            named.append("and \(runners.count - leftoverRunnersNamed) more")
        }
        let subject = runners.count == 1 ? "a UI-test runner of an earlier run is" : "UI-test runners of an earlier run are"
        return .blocked("preflight: \(subject) still running from this checkout — \(named.joined(separator: ", ")). "
            + "A runner left running keeps the app from the foreground, so every test would fail to activate it; "
            + "run armador test-cleanup, then run again. Nothing was built or run")
    }
}
