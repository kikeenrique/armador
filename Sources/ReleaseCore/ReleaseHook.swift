//
//  ReleaseHook.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  A release step only some apps have, named by the app and run by armador as a mise task: the app's
//  `mise.toml` `[env]` sets the variable to the task and its arguments, and an app without the step
//  leaves it unset. armador knows when the step runs, not what it checks.
//

import Foundation

public struct ReleaseHook: Equatable, Sendable {
    /// Run on each fresh archive, with the platform appended (e.g. an audit that reads the archive's
    /// intermediates, which the next platform's archive replaces).
    public static let archiveAuditVariable = "RELEASE_ARCHIVE_AUDIT_TASK"
    /// Run once before anything is uploaded (e.g. a check that a server-side schema is deployed).
    public static let uploadCheckVariable = "RELEASE_UPLOAD_CHECK_TASK"

    /// The mise task and its fixed arguments.
    public let words: [String]

    /// nil when the variable is unset or blank: the app has no such step.
    public init?(environmentValue: String?) {
        let words = (environmentValue ?? "").split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else {
            return nil
        }
        self.words = words
    }

    public init?(variable: String, environment: [String: String] = ProcessInfo.processInfo.environment) {
        self.init(environmentValue: environment[variable])
    }

    /// The arguments for `mise`: `run <task> <fixed arguments…> <extra…>`.
    public func miseArguments(appending extra: [String] = []) -> [String] {
        ["run"] + words + extra
    }
}
