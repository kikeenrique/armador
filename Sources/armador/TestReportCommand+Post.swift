//
//  TestReportCommand+Post.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test-report --post` — this job's section of the commit's PR comment, through `gh`. It
//  reports and never gates: off GitHub Actions, and on any failure (a fork's PR gets a read-only token),
//  it prints one warning and exits 0 (specs/build-and-commands.md § Test sessions and the session report).
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

extension TestReportCommand {
    /// Runs `gh` for ``GitHubCLIClient``: stdout is the data (stderr passes through to the log), a request
    /// body goes on stdin from `build/TestReport-comment-request.json`, and each call is bounded by
    /// `CICommentPoster.perCallTimeout`, sized with the poster's worst case to fit its own budget.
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
