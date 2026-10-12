//
//  TestReportCommand+Post.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-report --post` — this job's section of the commit's pull-request comment
//  (``CIComment``), written by ``CICommentPoster`` through the `gh` CLI. The workflows run it as each test
//  job's last step, `Post test report`, after a red test step too.
//
//  It REPORTS, it never gates: off GitHub Actions (`GITHUB_ACTIONS` is not `true`) it says so and exits 0,
//  and every failure on CI — a runner variable missing, `gh` absent or refused (a fork's PR gets a
//  read-only token), an answer that does not read — is one `warning:` line and exit 0. What it reads: the
//  session's run records and noted passes in `build/` (the same scope as the report file); `GITHUB_REPOSITORY`,
//  `GITHUB_RUN_ID`, `GITHUB_RUN_ATTEMPT`, `GITHUB_WORKFLOW`, `GITHUB_EVENT_NAME`, `GITHUB_EVENT_PATH`,
//  `GITHUB_SHA`, `GITHUB_REF_NAME`, `GITHUB_HEAD_REF` (``CICommentContext``); `gh` authenticates from
//  `GH_TOKEN`.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

extension TestReportCommand {
    /// Runs `gh` for ``GitHubCLIClient``: stdout is the data (stderr passes through to the log), a request
    /// body goes on stdin from `build/TestReport-comment-request.json`, and each call is bounded by
    /// `CICommentPoster.perCallTimeout`, sized with the poster's worst case to fit the step's limit.
    static func gh(buildDir: URL) -> GitHubCLIClient.Runner {
        { arguments, input in
            var inputFile: URL?
            if let input {
                let file = buildDir.appendingPathComponent("TestReport-comment-request.json")
                try FileManager.default.createDirectory(at: buildDir, withIntermediateDirectories: true)
                try input.write(to: file, options: .atomic)
                inputFile = file
            }
            let output = try await Shell.run("gh",
                                             arguments,
                                             stream: false,
                                             mergeStandardError: false,
                                             input: inputFile,
                                             timeout: CICommentPoster.perCallTimeout)
            return Data(output.utf8)
        }
    }

    /// Posts this job's section; logs what happened and never throws.
    func postComment() async {
        let environment = ProcessInfo.processInfo.environment
        guard environment["GITHUB_ACTIONS"] == "true" else {
            ArmadorLog.diagnostics
                .warning("⚠︎ test report: --post runs on GitHub Actions only (GITHUB_ACTIONS is not true) — nothing posted")
            return
        }
        let layout = ReleaseLayout.fromEnvironment()
        let sessions = TestSessionStore(buildDir: layout.buildDir)
        let scope = resolveScope(sessions)
        let contents = TestRunRecordStore(buildDir: layout.buildDir).read()
        for name in contents.unreadable {
            ArmadorLog.diagnostics.warning("⚠︎ test report: build/\(name) is not a run record this armador reads — skipped")
        }
        let records = scope.records(contents.records)
        if records.isEmpty {
            ArmadorLog.output.info("▶ comment: no run record in build/ belongs to \(scope.summary) — the section says so")
        }
        do {
            let event = environment["GITHUB_EVENT_PATH"].flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0)) }
            let context = try CICommentContext(environment: environment, event: event)
            let name = jobName ?? environment["GITHUB_JOB"] ?? "job"
            let poster = CICommentPoster(context: context,
                                         jobName: name,
                                         jobStatus: jobStatus,
                                         records: records,
                                         passes: scope.passes(readPasses(sessions), records: records),
                                         now: Date(),
                                         client: GitHubCLIClient(repository: context.repository,
                                                                 runner: Self.gh(buildDir: layout.buildDir))) {
                try? await Task.sleep(for: .seconds($0))
            }
            let report = try await poster.post()
            for warning in report.warnings {
                ArmadorLog.diagnostics.warning("⚠︎ test report: \(warning)")
            }
            let section = "\(context.workflow) / \(name), attempt \(context.runAttempt)"
            switch report.outcome {
            case let .created(pullRequest, commentID):
                ArmadorLog.output.info("▶ comment: created on PR #\(pullRequest) (comment \(commentID)) — \(section)")
            case let .updated(pullRequest, commentID):
                ArmadorLog.output.info("▶ comment: updated on PR #\(pullRequest) (comment \(commentID)) — \(section)")
            case let .noPullRequest(branch):
                ArmadorLog.output.info("▶ comment: no open PR has \(branch) as its head — nothing posted")
            }
            if !report.removedDuplicates.isEmpty {
                let ids = report.removedDuplicates.map(String.init).joined(separator: ", ")
                ArmadorLog.output.info("▶ comment: merged and deleted duplicate comment(s) \(ids)")
            }
        } catch {
            ArmadorLog.diagnostics.warning("⚠︎ test report: the PR comment was not posted — \(error)")
        }
    }
}
