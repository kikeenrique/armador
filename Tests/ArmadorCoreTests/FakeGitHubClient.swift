//
//  FakeGitHubClient.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation

/// An in-memory GitHub for ``CICommentPoster``'s tests: PR comments by issue, a jobs list, open PRs by
/// branch, and a log of every call. `beforeRead` runs before each single-comment read, so a test can edit
/// the comment "from another job" between the poster's read and its write. `afterCreate` runs after a
/// create, so a test can add the comment another job created in the same instant.
final class FakeGitHubClient: GitHubClient {
    var comments: [Int: [GitHubComment]] = [:]
    var jobList: [GitHubJob] = []
    var pullRequests: [String: [Int]] = [:]
    var failJobs = false
    var failDeletes = false
    var beforeRead: ((FakeGitHubClient, Int) -> Void)?
    var afterCreate: ((FakeGitHubClient, Int) -> Void)?
    private(set) var calls: [String] = []
    private var nextID = 100
    private var clock = 0

    /// A fresh `updated_at`, strictly later than the last one.
    func stamp() -> String {
        clock += 1
        return "2026-09-28T12:00:\(String(format: "%02d", clock))Z"
    }

    /// Adds a comment to an issue as `login` — with the next id, or `id` — returning it.
    @discardableResult
    func add(issue: Int, body: String, login: String = GitHubComment.actionsBot, id: Int? = nil) -> GitHubComment {
        let commentID = id ?? {
            nextID += 1
            return nextID
        }()
        let comment = GitHubComment(id: commentID, body: body, updatedAt: stamp(), user: .init(login: login))
        comments[issue, default: []].append(comment)
        return comment
    }

    /// Replaces a comment's body in place, as another job's PATCH would.
    func edit(id: Int, body: String) {
        for (issue, list) in comments {
            if let index = list.firstIndex(where: { $0.id == id }) {
                let old = list[index]
                comments[issue]?[index] = GitHubComment(id: id, body: body, updatedAt: stamp(), user: old.user)
            }
        }
    }

    func body(of id: Int) -> String? {
        comments.values.joined().first { $0.id == id }?.body
    }

    func jobs(runID: String, attempt: Int) throws -> [GitHubJob] {
        calls.append("jobs \(runID) \(attempt)")
        if failJobs {
            throw CICommentError.github("gh api jobs failed: HTTP 403")
        }
        return jobList
    }

    func openPullRequests(head branch: String) throws -> [Int] {
        calls.append("pr list \(branch)")
        return pullRequests[branch] ?? []
    }

    func comments(issue: Int) throws -> [GitHubComment] {
        calls.append("list \(issue)")
        return comments[issue] ?? []
    }

    func comment(id: Int) throws -> GitHubComment {
        calls.append("get \(id)")
        beforeRead?(self, id)
        guard let comment = comments.values.joined().first(where: { $0.id == id }) else {
            throw CICommentError.github("HTTP 404")
        }
        return comment
    }

    func createComment(issue: Int, body: String) throws -> GitHubComment {
        calls.append("create \(issue)")
        let comment = add(issue: issue, body: body)
        afterCreate?(self, issue)
        return comment
    }

    func updateComment(id: Int, body: String) throws -> GitHubComment {
        calls.append("update \(id)")
        edit(id: id, body: body)
        guard let comment = comments.values.joined().first(where: { $0.id == id }) else {
            throw CICommentError.github("HTTP 404")
        }
        return comment
    }

    func deleteComment(id: Int) throws {
        calls.append("delete \(id)")
        if failDeletes {
            throw CICommentError.github("HTTP 404")
        }
        for issue in comments.keys {
            comments[issue]?.removeAll { $0.id == id }
        }
    }
}
