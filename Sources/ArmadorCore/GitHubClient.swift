//
//  GitHubClient.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The GitHub calls the PR comment's poster (``CICommentPoster``) makes, as a protocol so its tests run
//  against a recorded fake with no network. The real one is ``GitHubCLIClient``, over the `gh` CLI.
//  Every call throws ``CICommentError`` on failure.
//

public protocol GitHubClient {
    /// The jobs of one attempt of a workflow run.
    func jobs(runID: String, attempt: Int) throws -> [GitHubJob]
    /// The numbers of the open PRs whose head is `branch`, lowest first.
    func openPullRequests(head branch: String) throws -> [Int]
    /// Every comment on an issue or PR, oldest first.
    func comments(issue: Int) throws -> [GitHubComment]
    func comment(id: Int) throws -> GitHubComment
    func createComment(issue: Int, body: String) throws -> GitHubComment
    func updateComment(id: Int, body: String) throws -> GitHubComment
    func deleteComment(id: Int) throws
}
