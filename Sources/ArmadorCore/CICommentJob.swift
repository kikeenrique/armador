//
//  CICommentJob.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The CI job one section of the PR comment (``CIComment``) is about: workflow, display name, run
/// attempt, log URL when the jobs API gave one, and `job.status` as the report step saw it.
public struct CICommentJob: Sendable, Equatable {
    /// `job.status` when the step reported `failure`: a step outside the test runs failed.
    public static let failureStatus = "failure"

    public let workflow: String
    public let name: String
    public let attempt: Int
    public let logURL: String?
    /// `job.status` as the workflow passed it, or `nil` when it did not.
    public let jobStatus: String?

    /// The key the job's section is found by.
    public var key: CICommentSection.Key {
        CICommentSection.Key(workflow: workflow, job: name)
    }

    /// Whether the workflow said the job had already failed when the report step ran.
    public var failedOutsideTests: Bool {
        jobStatus == Self.failureStatus
    }

    public init(workflow: String, name: String, attempt: Int, logURL: String?, jobStatus: String?) {
        self.workflow = workflow
        self.name = name
        self.attempt = attempt
        self.logURL = logURL
        self.jobStatus = jobStatus
    }
}
