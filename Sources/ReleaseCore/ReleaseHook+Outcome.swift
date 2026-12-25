//
//  ReleaseHook+Outcome.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

extension ReleaseHook {
    /// What became of an app's release step at a place where it can run. A step that runs and fails is
    /// not here: it stops the command with an error of its own.
    public enum Outcome: Equatable, Sendable {
        /// The app defines the task, and it ran and passed.
        case passed
        /// The app defines no such task.
        case undefined
        /// The app defines the task, and the command line's `flag` skipped it.
        case skipped(flag: String)
    }

    /// The one line that says what became of the hook `task`, on `platform` when it runs once per
    /// platform: an app that never defined it reads that nothing was checked, instead of nothing at all.
    public static func outcomeLine(task: String, outcome: Outcome, platform: Platform? = nil) -> String {
        let name = platform.map { "\(task) \($0.rawValue)" } ?? task
        return switch outcome {
        case .passed:
            "✓ \(name): the app's task ran and passed"
        case .undefined:
            "↷ \(name): the app defines no such task, so nothing was checked"
        case let .skipped(flag):
            "⚠︎ \(name): the app's task was SKIPPED (\(flag)), so nothing was checked"
        }
    }
}
