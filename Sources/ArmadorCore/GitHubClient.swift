//
//  GitHubClient.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The GitHub calls ``CICommentPoster`` makes, as a protocol so its tests run against a recorded fake
/// with no network; the real one is ``GitHubCLIClient``.
///
/// Every call throws ``CICommentError`` on failure.
public protocol GitHubClient {
    /// The jobs of one attempt of a workflow run.
    func jobs(runID: String, attempt: Int) async throws -> [GitHubJob]
    /// The numbers of the open PRs whose head is `branch`, lowest first.
    func openPullRequests(head branch: String) async throws -> [Int]
    /// Every comment on an issue or PR, oldest first.
    func comments(issue: Int) async throws -> [GitHubComment]
    func comment(id: Int) async throws -> GitHubComment
    func createComment(issue: Int, body: String) async throws -> GitHubComment
    func updateComment(id: Int, body: String) async throws -> GitHubComment
    func deleteComment(id: Int) async throws
}
