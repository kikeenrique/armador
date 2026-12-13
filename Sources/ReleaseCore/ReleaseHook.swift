//
//  ReleaseHook.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A release step only some apps have, run by armador as a mise task of a fixed name: an app with the
//  step defines the task, and an app without it does not. armador knows when the step runs, not what it
//  checks.
//

import Foundation

public struct ReleaseHook: Equatable, Sendable {
    /// Run on each fresh archive, with the platform appended (e.g. an audit that reads the archive's
    /// intermediates, which the next platform's archive replaces).
    public static let archiveAuditTask = "release-archive-audit"
    /// Run once before anything is uploaded (e.g. a check that a server-side schema is deployed).
    public static let uploadCheckTask = "release-upload-check"

    /// The mise task.
    public let task: String

    /// The hook `task` when `tasks` (the app's mise task names) holds it; nil when the app has no such
    /// step.
    public init?(task: String, tasks: [String] = AppContextStore.current.tasks) {
        guard tasks.contains(task) else {
            return nil
        }
        self.task = task
    }

    /// The arguments for `mise`: `run <task> <extra…>`.
    public func miseArguments(appending extra: [String] = []) -> [String] {
        ["run", task] + extra
    }
}
