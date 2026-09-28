//
//  CICommentJob.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The CI job one section of the PR comment (``CIComment``) is about: the workflow and the job's display
//  name (the section's heading, `### <workflow> / <job>`), the run attempt the section reports, the job
//  log's URL when the jobs API gave one, and the job's status as the workflow step saw it (`job.status`:
//  `success` or `failure` at the time the report step runs). Pure.
//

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
