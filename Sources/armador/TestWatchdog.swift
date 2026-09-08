//
//  TestWatchdog.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The timer-and-signals half of ``InactivityWatchdogPlan`` / ``InactivityWatchdogState`` (TC-71):
//  drive the pure state machine from the live `xcodebuild | tee` stream and, when it says the host has
//  gone, print the cause, collect the evidence and stop the pipeline.
//
//  Why it exists: `-test-timeouts-enabled` bounds a running TEST. It cannot bound an xcodebuild that
//  never gets a test running — the 2026-09-08 `test-visionos` occurrence logged an app-host launch
//  failure (POSIX 64, "the system shell probably crashed"), zero `Test case` lines, and then nothing
//  at all for 22 min 27 s until the build was cancelled, shipping 0 artefacts. This is the only layer
//  above that failure, and it lives in armador so BOTH CI services inherit it from the one chokepoint
//  rather than from a per-service YAML timeout (AGENTS.md § CI/CD).
//
//  Threading: `TestCommand`'s thread is blocked inside `waitUntilExit()` for the whole run, so the
//  poll runs on its own serial queue and the pipeline's readability callback feeds it from another.
//  State is therefore lock-guarded — the same posture as `OutputCollector`. No `DispatchQueue.main`
//  anywhere: this is a CLI with no main queue being serviced, and a `.sync` hop onto it would deadlock
//  exactly the way `UITestCase`'s teardown did (test-coverage.md, 2026-09-06).
//

import ArmadorCore
import Foundation
import ReleaseCore

/// Watches one `armador test` invocation and kills it if xcodebuild stops talking.
final class TestWatchdog: @unchecked Sendable {
    private let plan: InactivityWatchdogPlan
    private let diagnostics: HostDiagnosticsPlan
    private let queue = DispatchQueue(label: "com.example.armador.test-watchdog")
    private let lock = NSLock()

    private var state: InactivityWatchdogState
    private var control: PipelineControl?
    private var timer: DispatchSourceTimer?
    private var verdict: InactivityWatchdogState.Verdict?
    private var announcedDeferral: String?

    /// The fatal verdict, once one has been reached — `nil` while the run is healthy or finished
    /// normally. `TestCommand` reads it to choose its exit code.
    var firedVerdict: InactivityWatchdogState.Verdict? {
        lock.lock()
        defer { lock.unlock() }
        return verdict
    }

    /// The callbacks to hand ``Shell/pipe(_:_:into:_:echo:supervisor:)``.
    ///
    /// `nil` when the plan is fully disabled, so `TEST_INACTIVITY_TIMEOUT=0` costs not even a timer.
    var supervisor: PipeSupervisor? {
        guard plan.isEnabled else {
            return nil
        }
        return PipeSupervisor(started: { [self] control in arm(control) },
                              output: { [self] data in record(data) },
                              finished: { [self] in stop() })
    }

    /// - Parameters:
    ///   - plan: the resolved thresholds.
    ///   - label: the run's result-bundle label, which names the diagnostics directory.
    ///   - buildDir: the repo's `build/` directory.
    ///   - startedAt: when the invocation began — the wall cap's origin and the crash-report cut-off.
    init(plan: InactivityWatchdogPlan, label: String, buildDir: URL, startedAt: Date) {
        self.plan = plan
        state = InactivityWatchdogState(plan: plan, startedAt: startedAt)
        diagnostics = HostDiagnosticsPlan(label: label,
                                          buildDir: buildDir,
                                          homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
                                          since: startedAt)
    }

    /// Cancel the poll. Idempotent, and safe to call after the watchdog has already fired.
    func stop() {
        lock.lock()
        let running = timer
        timer = nil
        lock.unlock()
        running?.cancel()
    }

    /// Start polling once both children of the pipeline are up.
    private func arm(_ control: PipelineControl) {
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + InactivityWatchdogPlan.pollInterval,
                        repeating: InactivityWatchdogPlan.pollInterval)
        source.setEventHandler { [self] in poll() }
        lock.lock()
        self.control = control
        timer = source
        lock.unlock()
        source.resume()
    }

    /// Feed the state machine.
    ///
    /// A chunk can split a UTF-8 sequence, so decoding is allowed to fail — but the bytes still
    /// arrived, which is the whole liveness signal. An undecodable chunk therefore stands in as a
    /// space: it resets the silence clock without overwriting the quoted last line with mojibake.
    private func record(_ data: Data) {
        let text = String(bytes: data, encoding: .utf8) ?? " "
        lock.lock()
        state.observe(text, at: Date())
        announcedDeferral = nil // A later collector episode is a new fact and says so again.
        lock.unlock()
    }

    /// One evaluation. Runs on ``queue``, so it is serial with itself and never re-enters.
    ///
    /// Two passes, not one, when the first says the run has gone silent (TC-72): the process tree is
    /// scanned only at that point — never on a healthy poll — and the verdict is re-taken with what it
    /// found, so a live `simctl diagnose` turns a kill into a deferral before anything is signalled.
    private func poll() {
        let now = Date()
        lock.lock()
        let alreadyFired = verdict != nil
        var current = state.verdict(now: now)
        let producer = control?.producerIdentifier
        lock.unlock()

        if !alreadyFired, case .silent = current, plan.defersToCollector, let producer {
            let found = DescendantScan.collector(under: producer)
            lock.lock()
            state.observeCollector(found, at: Date())
            current = state.verdict(now: Date())
            lock.unlock()
        }

        lock.lock()
        if !alreadyFired, current.isFatal {
            verdict = current
        }
        let control = control
        lock.unlock()

        if case let .deferred(kind, command, _) = current, let deferral = current.deferralLine {
            announce(deferral, key: "\(kind) \(command)")
            return
        }
        guard !alreadyFired, current.isFatal, let line = current.failureLine else {
            return
        }
        stop()
        FileHandle.standardError.write(Data((line + "\n").utf8))
        // Evidence BEFORE the signal: `processes.txt` has to describe the hang, not its wreckage.
        HostDiagnostics.collect(diagnostics, cause: line)
        control?.terminate(grace: InactivityWatchdogPlan.terminationGrace)
    }

    /// Print a deferral line once per collector, not once per five-second poll: a `simctl diagnose`
    /// over four clones can hold the run for minutes, and one line per poll would bury the log it is
    /// there to explain. A different collector (or the same one after output resumed) says so again.
    private func announce(_ line: String, key: String) {
        lock.lock()
        let isNew = announcedDeferral != key
        announcedDeferral = key
        lock.unlock()
        guard isNew else {
            return
        }
        FileHandle.standardError.write(Data((line + "\n").utf8))
    }
}
