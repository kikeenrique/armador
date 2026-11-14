//
//  LogStallAlertPoster.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Posts a ``LogStallAlert`` as a comment of its own on the run's PR, through the same ``GitHubClient``
/// as ``CICommentPoster``. A new comment rather than a section of the CI results comment, so GitHub
/// notifies the PR's readers. The caller turns a thrown error into a logged line: the alert never fails
/// a run.
public struct LogStallAlertPoster {
    /// What the post did.
    public enum Outcome: Sendable, Equatable {
        case posted(pullRequest: Int, commentID: Int)
        /// No open PR has this branch as its head.
        case noPullRequest(branch: String)
    }

    public let context: CICommentContext
    let client: GitHubClient

    public init(context: CICommentContext, client: GitHubClient) {
        self.context = context
        self.client = client
    }

    /// Posts `body` on the event's PR, or on the open PR whose head is the run's branch.
    public func post(body: String) async throws -> Outcome {
        let pullRequest: Int? = if let number = context.pullRequest {
            number
        } else {
            try await client.openPullRequests(head: context.branch).first
        }
        guard let number = pullRequest else {
            return .noPullRequest(branch: context.branch)
        }
        let comment = try await client.createComment(issue: number, body: body)
        return .posted(pullRequest: number, commentID: comment.id)
    }
}
