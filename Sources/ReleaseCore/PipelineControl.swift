//
//  PipelineControl.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The handle ``Shell/pipe(_:_:into:_:echo:supervisor:)`` hands a ``PipeSupervisor`` so a watcher can
//  stop a running pipeline. Signals live HERE, next to the `Process` objects they address, because a
//  half-killed pipeline is a worse hang than the one being cured: `tee` only sees EOF once every
//  writer has closed the pipe, so killing the producer alone can leave the consumer — and the
//  `waitUntilExit()` waiting on it — blocked for good.
//

import Foundation

/// Live control of a running `first | second` pipeline.
///
/// Handed to ``PipeSupervisor/started`` and safe to call from any thread; ``terminate(grace:)`` is
/// idempotent, so a watchdog and a signal handler racing on it is harmless.
public final class PipelineControl: @unchecked Sendable {
    private let lock = NSLock()
    private let producer: Process
    private let consumer: Process
    private var hasTerminated = false

    /// The producer's pid, for a caller that wants to name it in a diagnostic.
    public var producerIdentifier: Int32 {
        producer.processIdentifier
    }

    init(producer: Process, consumer: Process) {
        self.producer = producer
        self.consumer = consumer
    }

    /// Stop the pipeline: SIGTERM the producer, allow `grace` seconds for it to exit, then SIGKILL it,
    /// and finally make sure the consumer is gone too.
    ///
    /// SIGTERM first is not politeness — xcodebuild tears down its own build and test children on it,
    /// which SIGKILL would orphan. Foundation's `Process` cannot put a child in its own process group
    /// (there is no `setpgid` hook), and this process's group contains `armador` itself, so signalling
    /// the *group* is not available; whatever survives xcodebuild's own teardown is recorded in the
    /// diagnostics bundle's `processes.txt` rather than guessed at.
    ///
    /// - Parameter grace: seconds to wait after SIGTERM before escalating to SIGKILL.
    public func terminate(grace: TimeInterval) {
        lock.lock()
        guard !hasTerminated else {
            lock.unlock()
            return
        }
        hasTerminated = true
        lock.unlock()

        stop(producer, grace: grace)
        // The consumer normally exits on its own the instant the producer's descriptors close; give it
        // that chance before forcing it, so a `tee` mid-write still flushes the partial log to disk.
        stop(consumer, grace: grace)
    }

    /// SIGTERM, wait, SIGKILL. Never throws: a process that exited between the check and the signal is
    /// exactly the outcome wanted.
    private func stop(_ process: Process, grace: TimeInterval) {
        guard process.isRunning else {
            return
        }
        process.terminate()
        let deadline = Date().addingTimeInterval(grace)
        while process.isRunning, Date() < deadline {
            Thread.sleep(forTimeInterval: 0.2)
        }
        if process.isRunning {
            kill(process.processIdentifier, SIGKILL)
        }
    }
}
