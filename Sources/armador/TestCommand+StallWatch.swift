//
//  TestCommand+StallWatch.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The stall alert: while the test line runs, the raw log is polled, and a silence of
//  `LogStallDetector.threshold` is reported on the console, as a GitHub annotation and as a PR comment.
//  It reports only — no process is ended and the exit code never changes (specs/testing-strategy.md
//  § CI time budget). Internal rather than private only because it lives in its own file.
//

import ArmadorCore
import Foundation
import Logging
import ReleaseCore

extension TestCommand {
    /// How often the raw log is polled, so a stall alerts at most this long after the threshold.
    static let stallPollInterval: Duration = .seconds(30)

    /// Polls `rawLog` until the task is cancelled, reporting each stall and each recovery.
    ///
    /// - Parameters:
    ///   - label: The run's label, as the messages name it.
    ///   - rawLog: The log the test line tees into.
    ///   - layout: The repository layout, for the log's displayed path and the `gh` request file.
    static func watchForStall(label: String, rawLog: URL, layout: ReleaseLayout) async {
        let clock = ContinuousClock()
        let start = clock.now
        let rootPrefix = layout.root.path + "/"
        let logPath = rawLog.path.hasPrefix(rootPrefix) ? String(rawLog.path.dropFirst(rootPrefix.count)) : rawLog.path
        var detector = LogStallDetector()
        while true {
            do {
                try await Task.sleep(for: stallPollInterval)
            } catch {
                return
            }
            let (size, tail) = readTail(of: rawLog)
            switch detector.observe(logSize: size, tail: tail, at: clock.now - start) {
            case let .stalled(silence, lastLine):
                await report(LogStallAlert(label: label, logPath: logPath, silence: silence, lastLine: lastLine),
                             buildDir: layout.buildDir)
            case let .resumed(silence):
                ArmadorLog.diagnostics.info("\(LogStallAlert.resumedLine(label: label, silence: silence))")
            case nil:
                break
            }
        }
    }

    /// The log's size and its last ``LogStallDetector/tailLength`` bytes; a log not yet written reads
    /// as empty.
    static func readTail(of log: URL) -> (size: UInt64, tail: Data) {
        guard let handle = try? FileHandle(forReadingFrom: log) else {
            return (0, Data())
        }
        defer {
            try? handle.close()
        }
        guard let size = try? handle.seekToEnd() else {
            return (0, Data())
        }
        let offset = size > UInt64(LogStallDetector.tailLength) ? size - UInt64(LogStallDetector.tailLength) : 0
        try? handle.seek(toOffset: offset)
        let tail = (try? handle.readToEnd()) ?? Data()
        return (size, tail)
    }

    /// The console line always; on GitHub Actions also the `::warning` annotation and, with `GH_TOKEN`
    /// set, the PR comment. A failed post is a logged line.
    static func report(_ alert: LogStallAlert, buildDir: URL) async {
        ArmadorLog.diagnostics.warning("\(alert.consoleLine)")
        // `GITHUB_ACTIONS` and the run's `GITHUB_*` values are where the runner says this is CI and which
        // run it is, like `GITHUB_STEP_SUMMARY` for the run summary — not a lane switch.
        let environment = ProcessInfo.processInfo.environment
        guard environment["GITHUB_ACTIONS"] == "true" else {
            return
        }
        // A workflow command must start its line, so it is written raw, without the log prefix.
        ArmadorLogStream.write(.standardOutput, alert.annotation + "\n")
        guard environment["GH_TOKEN"]?.isEmpty == false else {
            ArmadorLog.diagnostics.info("▶ stall: GH_TOKEN is not set in this step — no PR comment")
            return
        }
        do {
            let event = environment["GITHUB_EVENT_PATH"].flatMap { try? Data(contentsOf: URL(fileURLWithPath: $0)) }
            let context = try CICommentContext(environment: environment, event: event)
            let job = environment["GITHUB_JOB"] ?? "job"
            let server = environment["GITHUB_SERVER_URL"] ?? "https://github.com"
            let runURL = "\(server)/\(context.repository)/actions/runs/\(context.runID)"
            let runner = GitHubCLIRunner.gh(buildDir: buildDir, requestFile: "TestStall-comment-request.json")
            let poster = LogStallAlertPoster(context: context,
                                             client: GitHubCLIClient(repository: context.repository, runner: runner))
            switch try await poster.post(body: alert.commentBody(context: context, job: job, runURL: runURL)) {
            case let .posted(pullRequest, commentID):
                ArmadorLog.diagnostics.info("▶ stall: alert posted on PR #\(pullRequest) (comment \(commentID))")
            case let .noPullRequest(branch):
                ArmadorLog.diagnostics.info("▶ stall: no open PR has \(branch) as its head — no comment")
            }
        } catch {
            ArmadorLog.diagnostics.warning("⚠︎ stall: the PR comment was not posted — \(error)")
        }
    }
}
