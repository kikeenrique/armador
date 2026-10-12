//
//  TestReportCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-report [--session <id> | --all] [--output <path>]` — renders one Markdown report
//  (``TestReport``) over the run records in `build/` (`TestRun-<label>.json`) that belong to a session,
//  plus the pass verdicts the session's task noted, and writes it to `build/TestReport.md`.
//
//  The session is the current one by default, resolved exactly as `armador test` resolves the id it
//  records (``TestSession``); `--session` names one; `--all` takes every record present. The report
//  REPORTS, it does not gate: it exits 0 whatever the tests did, and non-zero only for a usage error or
//  when no record matches.
//
//  `--post [--job-name <name>] [--job-status <status>]` instead writes the session's runs into the commit's
//  ONE pull-request comment, as this job's section (``CIComment``, ``CICommentPoster``;
//  `TestReportCommand+Post.swift`). CI only, and it never fails the job: every problem is a `warning:`
//  line and exit 0.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct TestReportCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-report",
        abstract: "Render one Markdown report over a test session's run records (build/TestReport.md).",
        discussion: """
        Reads build/TestRun-<label>.json and build/TestSession-passes.json. The session is the current \
        one (build/TestSession.json, or the GitHub Actions run, attempt and job) unless --session or \
        --all says otherwise. Exits 0 whatever the tests did. With --post (GitHub Actions only), writes \
        the runs into the commit's pull-request comment as this job's section instead, through the gh \
        CLI (GH_TOKEN); any problem there is a warning, never a failure.
        """
    )

    @Flag(help: "On GitHub Actions: write this job's section into the commit's PR comment (gh, GH_TOKEN).")
    var post = false

    @Option(help: "With --post: the job's display name, as the workflow's `name:` spells it (default: GITHUB_JOB).")
    var jobName: String?

    @Option(help: "With --post: the workflow's `job.status` (`failure` marks the job red whatever the runs did).")
    var jobStatus: String?

    @Option(help: "Report on this session id instead of the current one.")
    var session: String?

    @Flag(help: "Report on every run record in build/, whatever its session.")
    var all = false

    @Option(help: "Where to write the report (default: build/TestReport.md).")
    var output: String?

    func validate() throws {
        if all, session != nil {
            throw ValidationError("--session and --all are exclusive — pass one")
        }
        if !post, jobName != nil || jobStatus != nil {
            throw ValidationError("--job-name and --job-status go with --post")
        }
        if post, output != nil {
            throw ValidationError("--output writes the report file; --post writes the PR comment — pass one")
        }
    }

    func run() async throws {
        if post {
            await postComment()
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
        guard !records.isEmpty else {
            ArmadorLog.diagnostics.error("✗ test report: no run record in build/ belongs to \(scope.summary)")
            throw ExitCode(1)
        }

        let markdown = TestReport.markdown(records: records,
                                           passes: scope.passes(readPasses(sessions), records: records),
                                           now: Date(),
                                           localBranch: GitCheckoutBranch.read(repositoryRoot: layout.root))
        let destination = output.map { URL(fileURLWithPath: $0, relativeTo: layout.root).standardizedFileURL }
            ?? layout.buildDir.appendingPathComponent("TestReport.md")
        try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(markdown.utf8).write(to: destination, options: .atomic)
        ArmadorLog.output.info("▶ report: \(destination.path) — \(records.count) run record(s), \(scope.summary)")
    }

    /// `--all`, `--session <id>`, or the current session by ``TestSession``'s rules.
    func resolveScope(_ sessions: TestSessionStore) -> TestReportScope {
        if all {
            return .all
        }
        if let session {
            return .session(session)
        }
        let resolution = sessions.resolveSessionID(environment: ProcessInfo.processInfo.environment)
        if resolution.source == .fresh {
            let source = resolution.source.summary
            ArmadorLog.diagnostics.warning("⚠︎ test report: no current session (\(source)) — pass --session <id> or --all")
        }
        return .session(resolution.id)
    }

    /// The noted passes; an unreadable passes file is stated and reported as none.
    func readPasses(_ sessions: TestSessionStore) -> TestSessionPasses {
        do {
            return try sessions.readPasses()
        } catch {
            ArmadorLog.diagnostics
                .warning("⚠︎ test report: \(sessions.passesFile.path) could not be read (\(error)) — no pass verdicts shown")
            return TestSessionPasses()
        }
    }
}
