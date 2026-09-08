//
//  PipeSupervisor.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The optional watcher ``Shell/pipe(_:_:into:_:echo:supervisor:)`` reports a running pipeline to.
//  It exists so the ONE `xcodebuild test` chokepoint can be supervised without a second copy of the
//  spawn/pipe/wait code living outside `Shell` (ADR-0022's "one place the CLI shells out"): the
//  policy — how long silence is allowed, what to collect, what to print — stays in the caller.
//
//  Every callback runs on a background queue while the caller's thread is inside `waitUntilExit()`,
//  so an implementation must be safe to call off the main thread.
//

import Foundation

/// Callbacks a caller of ``Shell/pipe(_:_:into:_:echo:supervisor:)`` can supply to watch — and stop —
/// a running pipeline.
///
/// Used by `armador test`'s inactivity watchdog (TC-71); `nil` everywhere else, which leaves the
/// pipeline's behaviour byte-identical to what it was before the parameter existed.
public struct PipeSupervisor: Sendable {
    /// Called once, immediately after both children are running, with the handle that can stop them.
    public let started: @Sendable (PipelineControl) -> Void

    /// Called for every chunk read from the consumer's output — the same bytes that reach this
    /// process's stderr, so it is a faithful liveness signal for the pipeline as a whole.
    public let output: @Sendable (Data) -> Void

    /// Called once, after both children have exited and the pipe has been drained.
    public let finished: @Sendable () -> Void

    /// - Parameters:
    ///   - started: receives the ``PipelineControl`` for the freshly launched pipeline.
    ///   - output: receives each chunk of pipeline output as it is read.
    ///   - finished: runs after both children exit, whether they succeeded, failed or were killed.
    public init(started: @escaping @Sendable (PipelineControl) -> Void,
                output: @escaping @Sendable (Data) -> Void,
                finished: @escaping @Sendable () -> Void) {
        self.started = started
        self.output = output
        self.finished = finished
    }
}
