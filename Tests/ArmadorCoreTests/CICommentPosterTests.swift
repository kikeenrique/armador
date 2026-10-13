//
//  CICommentPosterTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("CICommentPoster")
struct CICommentPosterTests {
    /// The waits the poster asked for.
    final class SleepLog {
        var values: [TimeInterval] = []
    }

    private let now = Date(timeIntervalSince1970: 1_790_000_600)
    private let sha = "1a2b3c4d5e6f7a8b"

    private func pushContext(attempt: String = "1") throws -> CICommentContext {
        try CICommentContext(environment: [
            "GITHUB_REPOSITORY": "owner/repo",
            "GITHUB_RUN_ID": "77",
            "GITHUB_RUN_ATTEMPT": attempt,
            "GITHUB_WORKFLOW": "push",
            "GITHUB_EVENT_NAME": "push",
            "GITHUB_SHA": sha,
            "GITHUB_REF_NAME": "feature/x"
        ], event: nil)
    }

    private func poster(_ client: FakeGitHubClient,
                        context: CICommentContext? = nil,
                        job: String = "Build & Unit Tests",
                        slept: SleepLog = SleepLog()) throws -> CICommentPoster {
        try CICommentPoster(context: context ?? pushContext(),
                            jobName: job,
                            jobStatus: "success",
                            records: [TestReportFixtures.record(label: "Unit")],
                            passes: [],
                            now: now,
                            client: client) { slept.values.append($0) }
    }

    @Test("A push finds its PR by branch, creates the comment, and links the job log")
    func createOnPush() async throws {
        // Given: an open PR for the branch, no comment yet, and the run's jobs list.
        let client = FakeGitHubClient()
        client.pullRequests["feature/x"] = [12]
        client.jobList = [GitHubJob(name: "Build & Unit Tests", htmlURL: "https://github.com/owner/repo/actions/runs/77/job/5")]

        // When: the job posts.
        let report = try await poster(client).post()

        // Then: one comment on PR 12, carrying the job's section with its log link.
        #expect(report.outcome == .created(pullRequest: 12, commentID: 101))
        #expect(report.warnings.isEmpty && report.removedDuplicates.isEmpty)
        let body = try #require(client.body(of: 101))
        #expect(body.hasPrefix("## CI results — 1a2b3c4 · feature/x\n"))
        #expect(body.contains("[job log](https://github.com/owner/repo/actions/runs/77/job/5)"))
    }

    @Test("A pull_request event takes the PR and the head commit from the payload, never GITHUB_SHA")
    func pullRequestEvent() async throws {
        // Given: a pull_request event whose GITHUB_SHA is GitHub's merge commit.
        let event = Data(#"{"pull_request":{"number":34,"head":{"sha":"\#(sha)","ref":"feature/x"}}}"#.utf8)
        let context = try CICommentContext(environment: [
            "GITHUB_REPOSITORY": "owner/repo", "GITHUB_RUN_ID": "88", "GITHUB_RUN_ATTEMPT": "2",
            "GITHUB_WORKFLOW": "pull-request", "GITHUB_EVENT_NAME": "pull_request",
            "GITHUB_SHA": "ffffffffmerge", "GITHUB_REF_NAME": "34/merge", "GITHUB_HEAD_REF": "feature/x"
        ], event: event)
        let client = FakeGitHubClient()

        // When: the job posts.
        let report = try await poster(client, context: context, job: "Tests (iOS)").post()

        // Then: the PR is the payload's (no branch lookup), and the comment is the head commit's, at attempt 2.
        #expect(context.sha == sha && context.pullRequest == 34 && context.branch == "feature/x" && context.runAttempt == 2)
        #expect(report.outcome == .created(pullRequest: 34, commentID: 101))
        #expect(!client.calls.contains { $0.hasPrefix("pr list") })
        #expect(client.body(of: 101)?.contains("### pull-request / Tests (iOS)\n✅ **passed** · attempt 2") == true)
    }

    @Test("A branch with no open PR posts nothing and is not a failure")
    func noPullRequest() async throws {
        // Given: no PR for the branch.
        let client = FakeGitHubClient()

        // When: the job posts.
        let report = try await poster(client).post()

        // Then: nothing is created.
        #expect(report.outcome == .noPullRequest(branch: "feature/x"))
        #expect(!client.calls.contains { $0.hasPrefix("create") })
    }

    @Test("The comment is found by its commit's title and the bot's login; others are left alone")
    func lookup() async throws {
        // Given: a human's comment with the same title, the bot's comment for another commit, and the bot's
        // comment for this commit.
        let client = FakeGitHubClient()
        client.pullRequests["feature/x"] = [12]
        client.add(issue: 12, body: "## CI results — 1a2b3c4 · feature/x\n\nquoted", login: "someone")
        client.add(issue: 12, body: "## CI results — 9999999 · feature/x\n\nolder commit")
        let ours = client.add(issue: 12, body: "## CI results — 1a2b3c4 · feature/x\n\n### pull-request / Tests (iOS)\n"
            + "❌ **failed** · attempt 1 · tests 1 · 1 · 0 · 0 · 0 flaky · wall 0:10")

        // When: the push job posts.
        let report = try await poster(client).post()

        // Then: only the bot's comment for this commit is updated, and it keeps the iOS section.
        #expect(report.outcome == .updated(pullRequest: 12, commentID: ours.id))
        #expect(client.body(of: 101)?.hasSuffix("quoted") == true && client.body(of: 102)?.hasSuffix("older commit") == true)
        let body = try #require(client.body(of: ours.id))
        #expect(CIComment.sections(in: body).map(\.key.name) == ["pull-request / Tests (iOS)", "push / Build & Unit Tests"])
    }

    @Test("A comment edited between the read and the write is re-merged against its new body")
    func concurrentEdit() async throws {
        // Given: the commit's comment, and another job that adds its section right after the first re-read.
        let client = FakeGitHubClient()
        client.pullRequests["feature/x"] = [12]
        let ours = client.add(issue: 12, body: "## CI results — 1a2b3c4 · feature/x\n")
        var edits = 0
        client.beforeRead = { fake, id in
            guard edits == 0 else {
                return
            }
            edits += 1
            fake.edit(id: id, body: "## CI results — 1a2b3c4 · feature/x\n\n### pull-request / Tests (macOS)\n"
                + "✅ **passed** · attempt 1 · tests 3 · 0 · 0 · 0 · 0 flaky · wall 0:30")
        }
        let slept = SleepLog()

        // When: the push job posts.
        _ = try await poster(client, slept: slept).post()

        // Then: it waited once (1 s), merged again, and the other job's section survived.
        #expect(slept.values == [1])
        let body = try #require(client.body(of: ours.id))
        #expect(CIComment.sections(in: body).map(\.key.name) == ["pull-request / Tests (macOS)", "push / Build & Unit Tests"])
    }

    @Test("A comment that changes under every try is given up after three, with growing waits")
    func concurrentGiveUp() async throws {
        // Given: a comment someone edits before every read.
        let client = FakeGitHubClient()
        client.pullRequests["feature/x"] = [12]
        let ours = client.add(issue: 12, body: "## CI results — 1a2b3c4 · feature/x\n")
        client.beforeRead = { fake, id in fake.edit(id: id, body: "## CI results — 1a2b3c4 · feature/x\n") }
        let slept = SleepLog()

        // When/Then: the post throws, having tried three times, waited 1 s then 2 s, and never written.
        await #expect(throws: CICommentError.self) { try await poster(client, slept: slept).post() }
        #expect(slept.values == [1, 2])
        #expect(!client.calls.contains("update \(ours.id)"))
    }

    @Test("The poster's worst case — every gh call at its bound, both merges waiting — fits the step's limit")
    func worstCaseFitsTheStep() {
        // Given/When: the poster's bounds — tries, per-call limit, duplicates — and the step limit.
        let worst = CICommentPoster.worstCaseSeconds

        // Then: 16 calls × 6 s + 2 × (1 + 2) s = 102 s, under the 120 s `Post test report` limit.
        #expect(CICommentPoster.maxCalls == 16, "4 fixed calls + 2 merges of 4 calls + 4 deletes")
        #expect(worst == 102, "16 × 6 s + 2 × 3 s")
        #expect(worst < CICommentPoster.stepTimeout, "the post must finish inside the step's timeout-minutes")
    }

    @Test("Two jobs that both created a comment end with one: the newer is merged into the older and deleted")
    func duplicateCreate() async throws {
        // Given: no comment yet, and another job that creates one for the same commit in the same instant.
        let client = FakeGitHubClient()
        client.pullRequests["feature/x"] = [12]
        let other = CICommentJob(workflow: "pull-request", name: "Tests (iOS)", attempt: 1, logURL: nil, jobStatus: nil)
        let pending = CIComment.merge(existing: nil,
                                      own: { CIComment.jobSection(job: other, records: [], passes: [], detail: $0) },
                                      sha: sha,
                                      branch: "feature/x",
                                      now: now)
        var raced = false
        client.afterCreate = { fake, issue in
            guard !raced else {
                return
            }
            raced = true
            // The other job's create landed first, so its comment has the lower id.
            fake.add(issue: issue, body: pending, id: 50)
        }

        // When: the push job posts.
        let report = try await poster(client).post()

        // Then: the newer (ours, 101) is folded into the older (50) and deleted; one comment carries both jobs.
        #expect(report.outcome == .created(pullRequest: 12, commentID: 50))
        #expect(report.removedDuplicates == [101])
        let remaining = client.comments[12] ?? []
        #expect(remaining.count == 1)
        let body = try #require(remaining.first?.body)
        #expect(CIComment.sections(in: body).map(\.key.name) == ["pull-request / Tests (iOS)", "push / Build & Unit Tests"])
    }

    @Test("A jobs list that fails leaves the section without a link, as a warning")
    func jobsFailure() async throws {
        // Given: an open PR, and a jobs API that refuses.
        let client = FakeGitHubClient()
        client.pullRequests["feature/x"] = [12]
        client.failJobs = true

        // When: the job posts.
        let report = try await poster(client).post()

        // Then: the comment is still written, with no link, and the problem is stated.
        #expect(report.outcome == .created(pullRequest: 12, commentID: 101))
        #expect(report.warnings.count == 1 && report.warnings[0].contains("job log link could not be read"))
        #expect(client.body(of: 101)?.contains("[job log]") == false)
    }

    @Test("Off a pull_request event the context needs GITHUB_SHA and names what is missing")
    func missingVariable() {
        // Given: a push environment with no sha.
        let environment = [
            "GITHUB_REPOSITORY": "o/r",
            "GITHUB_RUN_ID": "1",
            "GITHUB_WORKFLOW": "push",
            "GITHUB_REF_NAME": "main"
        ]

        // When/Then: the context is refused, naming the variable; the attempt defaults to 1 where it reads.
        #expect(throws: CICommentError.missing("GITHUB_SHA")) {
            try CICommentContext(environment: environment, event: nil)
        }
    }
}
