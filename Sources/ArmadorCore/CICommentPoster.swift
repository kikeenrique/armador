//
//  CICommentPoster.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Posts one job's section into the commit's PR comment (``CIComment``) — `armador test-report --post`.
///
/// GitHub has no conditional update for comments, so a concurrent edit is detected by re-reading
/// `updated_at` before each write, and two comments created in the same instant are folded into the
/// oldest afterwards. The caller turns a thrown ``CICommentError`` into a warning: reporting never
/// fails a job. See `specs/testing-strategy.md` § The PR comment — one per commit, every test job.
public struct CICommentPoster {
    /// What the post did.
    public enum Outcome: Sendable, Equatable {
        case created(pullRequest: Int, commentID: Int)
        case updated(pullRequest: Int, commentID: Int)
        /// No open PR has this branch as its head.
        case noPullRequest(branch: String)
    }

    /// The outcome, the warnings met on the way, and the duplicate comments removed.
    public struct Report: Sendable, Equatable {
        public let outcome: Outcome
        public let warnings: [String]
        public let removedDuplicates: [Int]
    }

    /// Tries at merging into a comment that keeps changing under us.
    public static let maxAttempts = 3

    /// How long one `gh` call may take before it is stopped, sized so ``worstCaseSeconds`` stays under
    /// ``postBudget``.
    public static let perCallTimeout: TimeInterval = 6

    /// The most one post may take, in seconds. The workflows' `Post test report` step carries no time
    /// limit, so the poster bounds itself: its calls are sized to fit under this.
    public static let postBudget: TimeInterval = 120

    /// The most duplicate CI comments one commit is expected to carry: five jobs all creating one in
    /// the same instant, less the one that is kept. Four test jobs share a comment, so the bound is
    /// loose, not short.
    public static let maxDuplicates = 4

    /// The most `gh` calls one post makes, counted from ``post()``: the job-URL lookup, the PR lookup on
    /// a push, the comment list and the re-list after the write (4); the merge and the duplicate fold,
    /// each ``maxAttempts`` reads plus one write; and one delete per duplicate (``maxDuplicates``).
    /// Creating instead of merging costs fewer calls than the merge it replaces.
    public static var maxCalls: Int {
        4 + 2 * (maxAttempts + 1) + maxDuplicates
    }

    /// The waits one merge sleeps through when every try but the last finds the comment changed.
    public static var mergeWaits: TimeInterval {
        (0 ..< maxAttempts - 1).map(backoff(afterTry:)).reduce(0, +)
    }

    /// The longest one post can take: every call running to ``perCallTimeout`` and both merges sleeping
    /// through ``mergeWaits``. It must leave ``postBudget`` room for `mise run` and armador to start.
    /// It assumes `gh` exits on the SIGTERM the bound sends, as a Go program does by default; one that
    /// ignored it would add `Shell`'s kill grace to each call.
    public static var worstCaseSeconds: TimeInterval {
        TimeInterval(maxCalls) * perCallTimeout + 2 * mergeWaits
    }

    public let context: CICommentContext
    public let jobName: String
    public let jobStatus: String?
    public let records: [TestRunRecord]
    public let now: Date
    let client: GitHubClient
    let sleep: (TimeInterval) async -> Void

    public init(context: CICommentContext,
                jobName: String,
                jobStatus: String?,
                records: [TestRunRecord],
                now: Date,
                client: GitHubClient,
                sleep: @escaping (TimeInterval) async -> Void) {
        self.context = context
        self.jobName = jobName
        self.jobStatus = jobStatus
        self.records = records
        self.now = now
        self.client = client
        self.sleep = sleep
    }

    /// The wait before the retry that follows try `index` (0-based), doubling from 1 s.
    public static func backoff(afterTry index: Int) -> TimeInterval {
        TimeInterval(1 << index)
    }

    /// Posts the job's section.
    public func post() async throws -> Report {
        var warnings: [String] = []
        let jobLogURL = await logURL(warnings: &warnings)
        let job = CICommentJob(workflow: context.workflow,
                               name: jobName,
                               attempt: context.runAttempt,
                               logURL: jobLogURL,
                               jobStatus: jobStatus)
        let own = { (detail: TestReportDetail) in
            CIComment.jobSection(job: job, records: records, detail: detail)
        }
        let pullRequest: Int? = if let number = context.pullRequest {
            number
        } else {
            try await client.openPullRequests(head: context.branch).first
        }
        guard let number = pullRequest else {
            return Report(outcome: .noPullRequest(branch: context.branch), warnings: warnings, removedDuplicates: [])
        }

        let created: Bool
        if let existing = try await ciComments(issue: number).first {
            _ = try await write(into: existing) { body in
                CIComment.merge(existing: body, own: own, sha: context.sha, branch: context.branch, now: now)
            }
            created = false
        } else {
            let body = CIComment.merge(existing: nil, own: own, sha: context.sha, branch: context.branch, now: now)
            _ = try await client.createComment(issue: number, body: body)
            created = true
        }
        let (kept, removed) = try await removeDuplicates(issue: number, warnings: &warnings)
        let outcome: Outcome = created
            ? .created(pullRequest: number, commentID: kept)
            : .updated(pullRequest: number, commentID: kept)
        return Report(outcome: outcome, warnings: warnings, removedDuplicates: removed)
    }

    /// The job's log page, or `nil` with a warning.
    func logURL(warnings: inout [String]) async -> String? {
        do {
            let url = try await client.jobs(runID: context.runID, attempt: context.runAttempt)
                .first { $0.name == jobName }?
                .htmlURL
            if url == nil {
                warnings.append("no job named \(jobName) in run \(context.runID) attempt \(context.runAttempt) — "
                    + "the section has no job log link")
            }
            return url
        } catch {
            warnings.append("the job log link could not be read (\(error)) — the section has none")
            return nil
        }
    }

    /// The commit's CI comments on the PR, oldest first.
    func ciComments(issue: Int) async throws -> [GitHubComment] {
        try await client.comments(issue: issue).filter { $0.isCIComment(sha: context.sha) }.sorted { $0.id < $1.id }
    }

    /// Writes `build(body)` over `comment`, re-reading it before each write and rebuilding from the new
    /// body when it changed since the last read.
    func write(into comment: GitHubComment, build: (String) -> String) async throws -> GitHubComment {
        var current = comment
        for index in 0 ..< Self.maxAttempts {
            let body = build(current.body)
            let fresh = try await client.comment(id: current.id)
            if fresh.updatedAt == current.updatedAt {
                return try await client.updateComment(id: current.id, body: body)
            }
            current = fresh
            if index < Self.maxAttempts - 1 {
                await sleep(Self.backoff(afterTry: index))
            }
        }
        throw CICommentError.github("comment \(comment.id) changed under each of \(Self.maxAttempts) tries to merge into it "
            + "— this job's section was not written")
    }

    /// Folds every newer CI comment of the commit into the oldest and deletes the newer ones; returns the
    /// comment that holds the commit's results and the ids removed. A delete that fails — another job
    /// already removed it — is a warning.
    func removeDuplicates(issue: Int, warnings: inout [String]) async throws -> (kept: Int, removed: [Int]) {
        let comments = try await ciComments(issue: issue)
        guard let oldest = comments.first else {
            throw CICommentError.github("the comment written on PR #\(issue) is not in its comment list")
        }
        guard comments.count > 1 else {
            return (oldest.id, [])
        }
        let newer = Array(comments.dropFirst())
        _ = try await write(into: oldest) { body in
            CIComment.combine(bodies: [body] + newer.map(\.body), sha: context.sha, branch: context.branch, now: now)
        }
        var removed: [Int] = []
        for comment in newer {
            do {
                try await client.deleteComment(id: comment.id)
                removed.append(comment.id)
            } catch {
                warnings.append("duplicate comment \(comment.id) could not be deleted (\(error))")
            }
        }
        return (oldest.id, removed)
    }
}
