//
//  GitHubClient.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The GitHub calls the PR comment's poster (``CICommentPoster``) makes, as a protocol so its tests run
//  against a recorded fake with no network. The real one is ``GitHubCLIClient``, over the `gh` CLI.
//  Every call throws ``CICommentError`` on failure. Async because the real one runs a child process
//  through the async `Shell` (TC-155).
//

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
