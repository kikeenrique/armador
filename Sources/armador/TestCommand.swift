//
//  TestCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test <platform> [scheme] [xcodebuild args…]` — the test family's Swift home (ADR-0022),
//  replacing `run_suite` (mise/lib/test-common.sh) and the test/test-macos split with one
//  argument-style command. The suite tasks (test-unit/snapshot/accessibility/uitests/record)
//  are thin shims over this with their scheme, label, and worker-cap defaults.
//
//  Mirrors run_suite's observability contract: xcodebuild streams RAW and live (via `| tee`, so a
//  killed hang leaves a partial log on disk), then xcsift post-processes the saved log for the
//  structured summary (xcsift buffers its whole input, so piping it live would show nothing until the
//  end — the blind spot that once made a 54-minute CI hang invisible).
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct TestCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test",
        abstract: "Run tests for one platform (xcodebuild test | tee, then xcsift on the saved log)."
    )

    @Argument(help: "Platform to test on: ios | macos | visionos.")
    var platform: Platform

    @Argument(help: "Scheme to test (default: ExampleApp-Workspace; macos: Sample3DKit).")
    var scheme: String?

    @Option(name: .long, help: "Result-bundle label: build/TestResults-<label>.xcresult (empty → TestResults.xcresult).")
    var label: String = ""

    /// The visionOS XCUITest suites need this: parallel testing runs on a HEADLESS clone of the
    /// destination device, and the visionOS test runner only bootstraps against a rendered display
    /// (see reference/gotchas.md § visionOS XCUITest) — the clone dies with "Test crashed with signal
    /// kill … never finished bootstrapping". Direct-on-device (no clone) is how the pre-ADR-0022
    /// `run_uitest_visionos` / `armador uitest` always ran them.
    @Flag(name: .customLong("no-parallel"), help: "Test directly on the destination device (no simulator clones).")
    var noParallel: Bool = false

    /// The ONLY activation for the runner-local results archive (TC-50) — no env sniffing, no
    /// destination knob: who archives, and where, is readable off the command line plus this help
    /// text. The mise suite shims forward the token; the CI workflows pass it explicitly.
    @Flag(name: .customLong("archive-results"),
          help: "Archive this run's TestResults-<label>.xcresult + log to ~/ci-results/exampleapp (7-day retention).")
    var archiveResults: Bool = false

    @Argument(parsing: .allUnrecognized,
              help: "Extra xcodebuild arguments (e.g. -only-testing:…, -retry-tests-on-failure).")
    var xcodebuildArguments: [String] = []

    func run() throws {
        let layout = ReleaseLayout.fromEnvironment()
        let environment = ProcessInfo.processInfo.environment
        // Create this worktree's own device if it isn't there yet (TASK-0025) and address it BY UDID
        // (TC-70) — a name-based -destination is ambiguous the moment two devices share the name, and
        // xcodebuild then refuses to start before a single test runs.
        let destination = try SimulatorEnsure.destination(for: platform, environment: environment).destination

        // One machine-shape line per run, every platform (TC-69): a hosted VM label can hide two
        // different machines, and the resolved cap is the cheapest proof of which one this is.
        // Native macOS runs in-process, so it prints the shape and says the cap does not apply.
        // The full report is `armador machine` (a CI preamble step); this line renders from the SAME
        // `MachineShape`, so the shape sits in the same log as the lane's durations.
        let parallel = platform != .macOS && !noParallel
        let shape = MachineShape.current(environment: environment,
                                         workerCap: resolveWorkerCap(parallel: parallel, environment: environment))
        FileHandle.standardError.write(Data("▶ machine: \(shape.workerSummary)\n".utf8))

        // The other bound this run has, printed beside the worker cap so one log line pair records
        // both (TC-71): the per-test allowances below only bite once a test is EXECUTING, and the
        // failure that costs whole CI builds is an xcodebuild that never gets that far and never exits.
        let watchdogPlan = InactivityWatchdogPlan(environment: environment)
        FileHandle.standardError.write(Data("▶ watchdog: \(watchdogPlan.summary)\n".utf8))

        let invocation = makeInvocation(layout: layout,
                                        environment: environment,
                                        destination: destination,
                                        parallel: parallel,
                                        workers: shape.workerCap.workers)
        let rawLog = TestInvocation.rawLogURL(label: label, buildDir: layout.buildDir)

        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: invocation.resultBundle)

        // Forward Replay modes into the test host (xcodebuild strips unprefixed vars) — exported so
        // the spawned xcodebuild inherits them.
        for (key, value) in ReplayForwarding.forwardedVariables(from: environment) {
            setenv(key, value, 1)
        }

        // `xcodebuild … 2>&1 | tee <raw>` — capture the exit code but keep going, exactly like the
        // shell's `set +e` section: xcsift still summarizes a failed run.
        var xcodebuildFailure: CommandError?
        let watchdog = TestWatchdog(plan: watchdogPlan,
                                    label: label,
                                    buildDir: layout.buildDir,
                                    startedAt: Date())
        do {
            try Shell.pipe("xcodebuild",
                           invocation.xcodebuildArguments,
                           into: "tee",
                           [rawLog.path],
                           supervisor: watchdog.supervisor)
        } catch let error as CommandError {
            xcodebuildFailure = error
        }
        watchdog.stop()

        // Structured summary from the saved log (same input as piping live, minus the blind spot).
        var xcsiftFailure: CommandError?
        do {
            try Shell.pipe("cat", [rawLog.path], into: "xcsift", ["--xcbeautify", "-w", "-c", "-f", "toon"], echo: false)
        } catch let error as CommandError {
            xcsiftFailure = error
        }

        // Runner-local archive of THIS run's bundle + log (TC-50) — before any exit path, so a red run
        // is archived too; best-effort, it can never change the exit code below. It also runs BEFORE the
        // watchdog's `throw` below, which is what makes the exit-4 path archive: `HostDiagnostics` has
        // already written `build/host-diagnostics-<label>/` by the time the poll returns, so the
        // existence check here sees it and the evidence lands beside the run's `.xcresult` instead of
        // living only on the runner's `build/` (owner decision, 2026-09-08).
        let diagnosticsDirectory = HostDiagnosticsPlan.directoryURL(label: label, buildDir: layout.buildDir)
        ResultsArchive.perform(ResultsArchivePlan(
            requested: archiveResults,
            environment: environment,
            label: label,
            buildDir: layout.buildDir,
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            hostDiagnosticsExists: FileManager.default.fileExists(atPath: diagnosticsDirectory.path),
            now: Date()
        ))

        // The WATCHDOG comes first of all (TC-71). Killing xcodebuild leaves a signal-shaped exit code
        // and a truncated log, so every classification below would be a downstream lie: `65` would read
        // as "tests failed" and the 0-test tripwire as "your -only-testing filter is wrong". The
        // distinct code says what actually happened — the host stopped responding — and the evidence
        // for it is already in `build/host-diagnostics-<label>/`.
        if let verdict = watchdog.firedVerdict, let line = verdict.failureLine {
            FileHandle.standardError.write(Data("\(line) (exit \(InactivityWatchdogPlan.exitCode))\n".utf8))
            throw ExitCode(InactivityWatchdogPlan.exitCode)
        }
        // The xcodebuild failure comes next. The 0-test tripwire is about a vacuous exit-0 success
        // (see `verifySomethingRan`), and a failed run has a much better explanation to offer: an
        // `-only-testing` run whose target does not compile writes no `.xcresult` at all, so checking
        // the tripwire first told CI "-only-testing matched 0 tests (filter identifier wrong?)" and
        // buried the compile error — e.g. a broken ApplicationUITests during `test-uitests` pass 1b.
        if let xcodebuildFailure {
            throw ExitCode(xcodebuildFailure.exitCode)
        }
        if invocation.scopesWithOnlyTesting {
            try verifySomethingRan(bundle: invocation.resultBundle)
        }
        if let xcsiftFailure {
            throw ExitCode(xcsiftFailure.exitCode)
        }
        print("✓ tests OK: \(platform.rawValue) \(invocation.scheme)")
    }

    /// The cap plus the machine shape it came from. Native macOS tests run in-process — no simulator
    /// clones, so no parallel flags or worker cap; `--no-parallel` opts a simulator suite out of
    /// clones too (visionOS XCUITest — see the flag). Both still report the machine.
    private func resolveWorkerCap(parallel: Bool, environment: [String: String]) -> WorkerCap.Resolution {
        guard parallel else {
            let reason = platform == .macOS ? "native macOS, in-process" : "--no-parallel, direct on device"
            return WorkerCap.notApplicable(reason: reason,
                                           performanceCores: SystemInfo.performanceCores,
                                           memoryBytes: SystemInfo.memoryBytes)
        }
        return WorkerCap.resolution(override: environment["TEST_MAX_WORKERS"],
                                    performanceCores: SystemInfo.performanceCores,
                                    memoryBytes: SystemInfo.memoryBytes)
    }

    /// `destination` is already UDID-based for a simulator (TC-70), resolved by `SimulatorEnsure`
    /// in ``run()`` so the device is known to exist before xcodebuild is asked to address it.
    private func makeInvocation(layout: ReleaseLayout,
                                environment: [String: String],
                                destination: String,
                                parallel: Bool,
                                workers: Int?) -> TestInvocation {
        TestInvocation(
            scheme: scheme ?? TestInvocation.defaultScheme(for: platform),
            destination: destination,
            workspace: layout.root.appendingPathComponent(ReleaseConfig.workspaceName),
            resultBundle: TestInvocation.resultBundleURL(label: label, buildDir: layout.buildDir),
            parallel: parallel,
            workers: workers,
            defaultAllowance: environment["TEST_DEFAULT_ALLOWANCE"] ?? "120",
            maximumAllowance: environment["TEST_MAX_ALLOWANCE"] ?? "300",
            extraArguments: xcodebuildArguments
        )
    }

    /// Tripwire: an `-only-testing` run that executed 0 tests means the filter matched nothing — a
    /// vacuous exit-0 "success" (the Swift-Testing nested-suite identifier trap). Exit 3, like the shell.
    private func verifySomethingRan(bundle: URL) throws {
        let summary = try? Shell.run("xcrun",
                                     ["xcresulttool", "get", "test-results", "summary", "--path", bundle.path],
                                     echo: false)
        let total = summary.flatMap { TestResultsSummary.totalTestCount(fromJSON: Data($0.utf8)) }
        guard let total, total > 0 else {
            FileHandle.standardError.write(Data(
                "❌ -only-testing matched 0 tests — nothing ran (filter identifier wrong?).\n".utf8
            ))
            throw ExitCode(3)
        }
    }
}
