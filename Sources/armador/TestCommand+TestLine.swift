//
//  TestCommand+TestLine.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The run itself, through the `--xcodebuild` route (`XcodebuildRoute`): `<program> … 2>&1 | tee <raw log>`,
//  composed and run by `XcodebuildRoute.teeTestLine` (ArmadorCore), which on the via-tuist route redacts
//  presigned storage URLs in the console copy and the raw log as they stream
//  (`PresignedURLRedactingFilter`). Split out of `TestCommand.swift` (SwiftLint's body limits); the member
//  is internal rather than private only because it lives in this file.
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
        // as `tuist xcodebuild …` (`XcodebuildRoute.command(for:)`); the route also picks the line filter.
        let launch = route.command(for: invocation)
        var failure: CommandError?
        var pipelineError: (any Error)?
        do {
            try await route.teeTestLine(launch, into: rawLog)
        } catch let error as CommandError {
            failure = error
        } catch {
            pipelineError = error
        }
        return (failure, pipelineError)
    }
}
