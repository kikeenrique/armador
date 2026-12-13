//
//  TestCommand+TestLine.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The test line itself, `<program> … 2>&1 | tee <raw log>`, run by `XcodebuildRoute.teeTestLine`
//  (specs/build-and-commands.md § The xcodebuild route: `--xcodebuild direct|via-tuist`). Internal
//  rather than private only because it lives in its own file.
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
    ///   before it propagates.
    ///
    /// The stall watch (``watchForStall(label:rawLog:layout:)``) runs beside the line in every mode and
    /// ends with it; it only reports.
    func runTestLine(invocation: TestInvocation,
                     rawLog: URL) async -> (failure: CommandError?, pipelineError: (any Error)?) {
        let launch = route.command(for: invocation)
        let label = runLabel
        let layout = ReleaseLayout.fromEnvironment()
        let watch = Task {
            await Self.watchForStall(label: label, rawLog: rawLog, layout: layout)
        }
        var failure: CommandError?
        var pipelineError: (any Error)?
        do {
            try await route.teeTestLine(launch, into: rawLog)
        } catch let error as CommandError {
            failure = error
        } catch {
            pipelineError = error
        }
        // Waited for, so an alert being written as the line ends lands before the run summary.
        watch.cancel()
        await watch.value
        return (failure, pipelineError)
    }
}
