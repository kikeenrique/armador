//
//  CICommentContext.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  What `armador test-report --post` reads from the GitHub Actions runner to find its comment: the
//  repository, the run and its attempt, the workflow, the event, and — the comment's identity — the head
//  commit and branch. For a `pull_request` event these come from the event payload (`$GITHUB_EVENT_PATH`):
//  `GITHUB_SHA` is then the MERGE commit GitHub built, not the commit that was pushed, so it would give
//  the PR lane a different comment from the push lane's. The payload also carries the PR number. Any other
//  event (a push, a manual dispatch) uses `GITHUB_SHA` and `GITHUB_REF_NAME`, and the PR is looked up by
//  branch (``CICommentPoster``). Pure: the environment and the payload are injected.
//

import Foundation

public struct CICommentContext: Sendable, Equatable {
    /// `owner/name`.
    public let repository: String
    public let runID: String
    public let runAttempt: Int
    public let workflow: String
    public let eventName: String
    /// The head commit the comment is for.
    public let sha: String
    /// The head branch, named in the title and used to find the PR of a push.
    public let branch: String
    /// The PR number, when the event names one.
    public let pullRequest: Int?

    /// - Throws: `CICommentError.missing` naming the first variable that is unset or empty.
    public init(environment: [String: String], event: Data?) throws {
        func value(_ name: String) throws -> String {
            guard let value = environment[name], !value.isEmpty else {
                throw CICommentError.missing(name)
            }
            return value
        }
        repository = try value("GITHUB_REPOSITORY")
        runID = try value("GITHUB_RUN_ID")
        runAttempt = Int(environment["GITHUB_RUN_ATTEMPT"] ?? "") ?? 1
        workflow = try value("GITHUB_WORKFLOW")
        eventName = environment["GITHUB_EVENT_NAME"] ?? ""
        // The part of the payload read: `pull_request.number`, `.head.sha`, `.head.ref`.
        let payload = event.flatMap { try? JSONSerialization.jsonObject(with: $0) } as? [String: Any]
        let pull = payload?["pull_request"] as? [String: Any]
        let head = pull?["head"] as? [String: Any]
        if eventName.hasPrefix("pull_request"), let headSHA = head?["sha"] as? String, !headSHA.isEmpty {
            sha = headSHA
            branch = head?["ref"] as? String ?? environment["GITHUB_HEAD_REF"] ?? ""
            pullRequest = pull?["number"] as? Int
        } else {
            sha = try value("GITHUB_SHA")
            branch = try value("GITHUB_REF_NAME")
            pullRequest = nil
        }
    }
}
