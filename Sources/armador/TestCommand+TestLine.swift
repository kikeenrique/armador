//
//  TestCommand+TestLine.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run itself, through the `--xcodebuild` route (`XcodebuildRoute`): `<program> … 2>&1 | tee <raw log>`,
//  and — for the via-tuist route — the file half of the presigned-URL redaction (`PresignedURLRedaction`,
//  ArmadorCore, holds the pure half and why it is a redaction rather than a filter). Split out of
//  `TestCommand.swift` (SwiftLint's body limits); the members are internal rather than private only
//  because they live in this file.
//

import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// Runs the test line through the `--xcodebuild` route, tee'd into `rawLog`, and hands back how it
    /// ended instead of throwing, so `run()` still summarizes a failed run.
    ///
    /// - Returns: `failure`, the launched program's non-zero exit (xcodebuild's, or Tuist's under
    ///   `--xcodebuild via-tuist`), which is the run's verdict; `pipelineError`, anything else the pipeline
    ///   threw (a child that could not be spawned) — held, not thrown, so the run summary is still written
    ///   before it propagates (TC-75).
    func runTestLine(invocation: TestInvocation,
                     rawLog: URL) async -> (failure: CommandError?, pipelineError: (any Error)?) {
        // The program and argv come from `--xcodebuild`: `xcodebuild …` directly, or the same line wrapped
        // as `tuist xcodebuild …` (`XcodebuildRoute.command(for:)`).
        let launch = route.command(for: invocation)
        var failure: CommandError?
        var pipelineError: (any Error)?
        do {
            try await Shell.pipe(launch.program,
                                 launch.arguments,
                                 into: "tee",
                                 [rawLog.path])
        } catch let error as CommandError {
            failure = error
        } catch {
            pipelineError = error
        }
        // Tuist's `--verbose` HTTP debug lines carry presigned storage URLs; their signature-bearing
        // parameters are redacted in the saved log before anything reads or archives it.
        if route.redactsRawLog {
            redactPresignedURLs(in: rawLog)
        }
        return (failure, pipelineError)
    }

    /// Rewrites `rawLog` with ``PresignedURLRedaction`` applied, after the run and before the xcsift
    /// passes, the results archive and CI's artifact upload read it. The file is written only when
    /// something was redacted. Best-effort, like the summary: a read or write failure prints one warning
    /// and never changes the exit code.
    ///
    /// After the run, not while it streams: Tuist uploads only once xcodebuild has exited, so the presigned
    /// URLs are the last lines of the log, and a run killed before that point has none to redact. The live
    /// console copy of the stream is not rewritten.
    func redactPresignedURLs(in rawLog: URL) {
        do {
            guard let text = try String(bytes: Data(contentsOf: rawLog), encoding: .utf8) else {
                ArmadorLog.diagnostics.warning("⚠︎ raw log: \(rawLog.path) is not UTF-8; presigned URLs not redacted")
                return
            }
            let redacted = PresignedURLRedaction.redact(text)
            guard redacted != text else {
                return
            }
            try redacted.write(to: rawLog, atomically: true, encoding: .utf8)
            ArmadorLog.diagnostics.info("▶ raw log: presigned storage URLs redacted in \(rawLog.lastPathComponent)")
        } catch {
            ArmadorLog.diagnostics.warning("⚠︎ raw log: could not redact presigned URLs in \(rawLog.path): \(error)")
        }
    }
}
