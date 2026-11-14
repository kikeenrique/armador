//
//  LogStallAlertTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("LogStallAlert — what a stalled test run says, and where")
struct LogStallAlertTests {
    private let sha = "1a2b3c4d5e6f7a8b"

    private func context(pullRequest: Int? = nil) throws -> CICommentContext {
        let event = pullRequest.map {
            Data(#"{"pull_request":{"number":\#($0),"head":{"sha":"\#(sha)","ref":"feature/x"}}}"#.utf8)
        }
        return try CICommentContext(environment: [
            "GITHUB_REPOSITORY": "owner/repo",
            "GITHUB_RUN_ID": "77",
            "GITHUB_RUN_ATTEMPT": "2",
            "GITHUB_WORKFLOW": "pull-request",
            "GITHUB_EVENT_NAME": pullRequest == nil ? "push" : "pull_request",
            "GITHUB_SHA": sha,
            "GITHUB_REF_NAME": "feature/x"
        ], event: event)
    }

    private func alert(lastLine: String? = "Testing started") -> LogStallAlert {
        LogStallAlert(label: "UITests-iOS",
                      logPath: "build/xcodebuild-UITests-iOS.log",
                      silence: .seconds(10 * 60 + 25),
                      lastLine: lastLine)
    }

    @Test("The comment names the job and run, the silence, the last line, and that nothing was killed")
    func commentBody() throws {
        // Given: a stall of 10 min 25 s on the iOS UI run of a PR's run.
        let context = try context(pullRequest: 70)

        // When: the comment body is built.
        let body = alert().commentBody(context: context, job: "ios", runURL: "https://github.com/owner/repo/actions/runs/77")

        // Then: every fact a reader needs is there, and the title is not the CI results comment's.
        #expect(body.hasPrefix("## ⚠︎ Test run stalled — UITests-iOS · 1a2b3c4\n"))
        #expect(body.contains("**pull-request / ios** (attempt 2)"))
        #expect(body.contains("`build/xcodebuild-UITests-iOS.log` for **10 minutes**"))
        #expect(body.contains("Nothing was killed: the run continues"))
        #expect(body.contains("```\nTesting started\n```"))
        #expect(body.contains("[Workflow run](https://github.com/owner/repo/actions/runs/77)"))
        let asComment = GitHubComment(id: 1, body: body, updatedAt: "", user: .init(login: GitHubComment.actionsBot))
        #expect(!asComment.isCIComment(sha: sha), "test-report --post must never merge the alert into its comment")
    }

    @Test("A last line holding backticks gets a longer fence; no line says so")
    func commentLastLineEdgeCases() throws {
        // Given: a last line with a triple backtick, and a run that wrote nothing.
        let context = try context()

        // When: both bodies are built.
        let fenced = alert(lastLine: "a ``` b").commentBody(context: context, job: "j", runURL: "u")
        let none = alert(lastLine: nil).commentBody(context: context, job: "j", runURL: "u")

        // Then: the line cannot close its fence, and the empty case reads as such.
        #expect(fenced.contains("````\na ``` b\n````"))
        #expect(none.contains("_none — the run has written no line yet_"))
    }

    @Test("The console line and the annotation say how long, which log, the last line, and that nothing is killed")
    func consoleAndAnnotation() {
        // Given: the stall.
        let alert = alert(lastLine: "50% done: step, next")

        // When / Then: the console line reads plainly.
        #expect(alert.consoleLine == "⚠︎ stall: UITests-iOS — no new line in build/xcodebuild-UITests-iOS.log for 10 min; "
            + "nothing is killed, the run continues. Last line: «50% done: step, next»")
        // And: the annotation is a workflow command whose title and message are escaped as GitHub reads them.
        #expect(alert.annotation == "::warning title=armador test stalled%3A UITests-iOS::No new line in "
            + "build/xcodebuild-UITests-iOS.log for 10 min; nothing is killed, the run continues. "
            + "Last line: «50%25 done: step, next»")
    }

    @Test("The recovery line names the run and the silence it ended")
    func resumedLine() {
        // Given / When / Then: a 14-minute silence on an unlabelled run.
        #expect(LogStallAlert.resumedLine(label: "", silence: .seconds(14 * 60 + 59))
            == "▶ stall: the unlabelled run — the log resumed after 14 min of silence")
    }

    @Test("The alert is a new comment on the event's PR")
    func postsOnEventPullRequest() async throws {
        // Given: a pull_request event naming PR 70.
        let client = FakeGitHubClient()

        // When: the alert is posted.
        let outcome = try await LogStallAlertPoster(context: context(pullRequest: 70), client: client).post(body: "B")

        // Then: one new comment on PR 70, with no branch lookup.
        #expect(outcome == .posted(pullRequest: 70, commentID: 101))
        #expect(client.calls == ["create 70"])
        #expect(client.body(of: 101) == "B")
    }

    @Test("A push finds its PR by branch, and no PR posts nothing")
    func postsByBranchOrNothing() async throws {
        // Given: a push whose branch has PR 12, and one whose branch has none.
        let withPR = FakeGitHubClient()
        withPR.pullRequests["feature/x"] = [12]
        let withoutPR = FakeGitHubClient()

        // When: the alert is posted on each.
        let found = try await LogStallAlertPoster(context: context(), client: withPR).post(body: "B")
        let missing = try await LogStallAlertPoster(context: context(), client: withoutPR).post(body: "B")

        // Then: the first comments on PR 12; the second only looks.
        #expect(found == .posted(pullRequest: 12, commentID: 101))
        #expect(missing == .noPullRequest(branch: "feature/x"))
        #expect(withoutPR.calls == ["pr list feature/x"])
    }
}
