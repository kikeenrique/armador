//
//  MacUITestPreflight+OtherRunners.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension MacUITestPreflight {
    /// The macOS UI-test runners in `table` that are not this checkout's left-over ones: another
    /// checkout's macOS UI run, under way or left behind (`reference/gotchas.md` § *Two checkouts' macOS UI
    /// test runs at the same time fail each other*).
    ///
    /// A runner of a simulator's run is not one: its bundle has no `Contents/MacOS`, and it drives the
    /// simulator, not this Mac's pointer.
    ///
    /// - Parameters:
    ///   - table: The process table.
    ///   - own: This checkout's left-over runners, which have a stop of their own (``leftoverVerdict(for:)``).
    static func otherRunners(in table: [ProcessTableEntry], besides own: [LeftoverTestProcess]) -> [ProcessTableEntry] {
        let ownPIDs = Set(own.map(\.entry.pid))
        return table.filter { isRunnerExecutable($0.command) && !ownPIDs.contains($0.pid) }
    }

    /// The verdict on the runners ``otherRunners(in:besides:)`` found: blocked, naming at most
    /// ``leftoverRunnersNamed`` of them by pid and name, when there is one; `nil` when there is none.
    /// `armador test-cleanup` is not named: it ends this checkout's processes alone.
    static func otherRunnersVerdict(for runners: [ProcessTableEntry]) -> MacUITestPreflightVerdict? {
        guard !runners.isEmpty else {
            return nil
        }
        var named = runners.prefix(leftoverRunnersNamed).map { "\($0.executableName) (pid \($0.pid))" }
        if runners.count > leftoverRunnersNamed {
            named.append("and \(runners.count - leftoverRunnersNamed) more")
        }
        let single = runners.count == 1
        let subject = single ? "a macOS UI-test run of another checkout is" : "macOS UI-test runs of other checkouts are"
        return .blocked("preflight: \(subject) under way — \(named.joined(separator: ", ")). "
            + "Two macOS UI runs at once fail each other's tests, since both drive the one pointer and front window; "
            + "wait for \(single ? "it" : "them") to end, or end \(single ? "it if its run is" : "them if their runs are") over, "
            + "then run again. Nothing was built or run")
    }
}
