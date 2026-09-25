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
//  structured summary (xcsift reports only once stdin closes — since 1.4.0 it *streams* its input, but it
//  still prints nothing before the end, re-verified on 1.4.2 — so piping it live would show nothing until
//  the run finished: the blind spot that once made a 54-minute CI hang invisible).
//
//  After the run, on every path — green, red, killed — a second, silent xcsift pass (`-f json`) feeds
//  the timing line, the near-allowance warning and the Markdown run summary (`build/TestSummary-<label>.md`,
//  plus `$GITHUB_STEP_SUMMARY` on GitHub). None of the three can change the exit code (TC-75).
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

    /// An explicit, discoverable option rather than an environment variable (owner decision,
    /// 2026-09-10): the per-test cost signal is configured where `--help` shows it and the pre-run banner
    /// repeats it, not in a variable a lane can be silently missing. The default lives on
    /// ``TestInvocation/slowTestThresholdSeconds``.
    @Option(name: .customLong("slow-threshold"),
            help: "Seconds above which a test is listed in the xcsift summary's slow_tests table; 0 omits the listing.")
    var slowThreshold: Double = TestInvocation.slowTestThresholdSeconds

    // MARK: - Machine + timeout options (were the `TEST_*` environment knobs until 2026-09-10)

    // Each of the seven options below replaces an environment variable of the same meaning (owner
    // decision: "env vars go always tied to hidden forgettable problems"). They are all OPTIONAL with
    // no default value, so the constant default lives in one place — `TestInvocation` /
    // `InactivityWatchdogPlan` — and the banner can say which numbers a flag moved and which are the
    // constants. `0` keeps the semantics the retired variables had: auto-size, or disarm.

    /// Replaces `TEST_MAX_WORKERS`. `0` lets xcodebuild auto-size (no
    /// `-maximum-parallel-testing-workers` flag); unpassed resolves the memory-aware cap in
    /// ``WorkerCap``.
    @Option(name: .customLong("max-workers"),
            help: "Parallel simulator clones; 0 lets xcodebuild auto-size. Default: the memory-aware cap.")
    var maxWorkers: Int?

    /// Replaces `TEST_DEFAULT_ALLOWANCE`. `0` omits `-default-test-execution-time-allowance`.
    @Option(name: .customLong("default-allowance"),
            help: "Seconds for -default-test-execution-time-allowance; 0 omits it. Default: 120.")
    var defaultAllowance: Double?

    /// Replaces `TEST_MAX_ALLOWANCE`. `0` omits `-maximum-test-execution-time-allowance`.
    @Option(name: .customLong("max-allowance"),
            help: "Seconds for -maximum-test-execution-time-allowance; 0 omits it. Default: 300.")
    var maxAllowance: Double?

    /// Replaces `TEST_INACTIVITY_TIMEOUT`. `0` disables the WHOLE watchdog — build arm and wall cap
    /// included, exactly as the variable did.
    @Option(name: .customLong("inactivity-timeout"),
            help: "Seconds of silence tolerated once testing started; 0 disables the whole watchdog. Default: 300.")
    var inactivityTimeout: Double?

    /// Replaces `TEST_INACTIVITY_BUILD_TIMEOUT`. `0` disables that arm alone.
    @Option(name: .customLong("inactivity-build-timeout"),
            help: "Seconds of silence tolerated while compiling; 0 disables that arm. Default: 180.")
    var inactivityBuildTimeout: Double?

    /// Replaces `TEST_INACTIVITY_COLLECTOR_TIMEOUT`. `0` never defers to a running collector.
    @Option(name: .customLong("inactivity-collector-timeout"),
            help: "Seconds of silence tolerated while a known collector runs; 0 never defers. Default: 660.")
    var inactivityCollectorTimeout: Double?

    /// Replaces `TEST_WALL_TIMEOUT`. Off by default; `0` also means off.
    @Option(name: .customLong("wall-timeout"),
            help: "Total seconds the invocation may run; 0 or unpassed means uncapped. Default: off.")
    var wallTimeout: Double?

    // MARK: - Recording

    // There is no list of test suites anywhere in armador (owner's rule, 2026-09-10): this command is a
    // wrapper over `xcodebuild test` and carries no project knowledge — no suite names, no skip lists,
    // and nothing it holds back. Every test runs on every run; the two flags below are MODES the run
    // asks the test process for, and WHICH fixture a mode reaches is decided by the plain
    // `-only-testing:` a caller types, forwarded verbatim:
    //   mise run test <platform> <Scheme> --record-replays=once -only-testing:<TestTarget>/<Suite>
    // Both flags translate into one third-party library's own switch and name no suite, which is the
    // line between wrapper behaviour and project knowledge (`WrapperHasNoProjectKnowledgeTests`).

    /// swift-snapshot-testing's re-record switch — a third-party knob with no programmatic equivalent a
    /// run can set from outside the test process, so armador exports its variable itself
    /// (``TestProcessVariables``). A person types the flag and never the variable.
    @Option(name: .customLong("record-snapshots"),
            help: "Snapshot reference policy: never | missing | failed | all. Sets the tool's variable internally.")
    var recordSnapshots: SnapshotRecordMode?

    /// Replay's record mode — the same shape as `--record-snapshots`, for the same reason
    /// (``ReplayRecordMode``): the trait takes no `record:`, so the library reads its own environment
    /// variable inside the test process and armador exports it.
    ///
    /// Unpassed exports nothing, which is Replay's own default: playback, and a missing archive fails.
    /// `once` records only what is missing and is the safe value to type; `rewrite` overwrites every
    /// archive the run reaches, so it wants an `-only-testing:` beside it.
    @Option(name: .customLong("record-replays"),
            help: "Record Replay HAR fixtures: none | once | rewrite. Sets the tool's variable internally.")
    var recordReplays: ReplayRecordMode?

    /// The visionOS XCUITest suites need this: parallel testing runs on a CLONE of the destination
    /// device, and the clone dies with "Test crashed with signal kill … never finished bootstrapping"
    /// (see reference/gotchas.md § visionOS XCUITest). What about a clone breaks it was never isolated
    /// — armador opens no simulator GUI at all since 2026-09-19, so "it needs a rendered display" is
    /// not the standing explanation (TC-78). Direct-on-device (no clone) is how the pre-ADR-0022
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

    /// Every numeric option rejects a negative value, loudly, before the run starts.
    ///
    /// `InactivityWatchdogPlan` already argued the case for its own bounds — "a typo must not be the
    /// reason a hang went unbounded" — but it answered a negative by silently taking the constant, while
    /// `--max-workers=-1` silently dropped the memory-aware cap and `--default-allowance=-5
    /// --max-allowance=-5` silently produced `-test-timeouts-enabled NO`, which is the shape of the
    /// 2026-07-07 CI outage. One rule for all eight (review finding 9.5): a negative is a typo, and a
    /// typo fails the invocation instead of disarming a bound. `0` keeps its documented meaning on each
    /// option — auto-size, or deliberately off.
    ///
    /// Only the `--flag=-1` spelling ever reached here; `--flag -1` fails inside ArgumentParser as a
    /// missing value.
    func validate() throws {
        let message = NumericOptionValidation.firstNegativeValueMessage([
            (flag: "--slow-threshold", value: slowThreshold),
            (flag: "--max-workers", value: maxWorkers.map(Double.init)),
            (flag: "--default-allowance", value: defaultAllowance),
            (flag: "--max-allowance", value: maxAllowance),
            (flag: "--inactivity-timeout", value: inactivityTimeout),
            (flag: "--inactivity-build-timeout", value: inactivityBuildTimeout),
            (flag: "--inactivity-collector-timeout", value: inactivityCollectorTimeout),
            (flag: "--wall-timeout", value: wallTimeout)
        ])
        if let message {
            throw ValidationError(message)
        }
    }

    func run() throws {
        // The wall time the timing line reports is the WHOLE invocation's — simulator resolution, the
        // build, the tests, every retry iteration xcodebuild runs inside this call, and the xcsift
        // passes — measured on a monotonic clock so a wall-clock adjustment cannot move it.
        let clock = ContinuousClock()
        let invocationStart = clock.now
        let layout = ReleaseLayout.fromEnvironment()
        // The Xcode comes first of everything: `xcodebuild`, the `simctl` behind the destination and
        // `xcresulttool` are all one toolchain's because the branch pins it in mise.toml [env] and
        // every child inherits it. Printed as the first banner line, beside the machine shape — which
        // Xcode rendered a lane is as much a fact about the run as which VM did. (The pin itself is
        // VERIFIED against what that Xcode reports by `armador machine`, the preamble step both CI
        // services run before this one.)
        let (_, environment) = try ToolchainEnvironment.resolve()
        // Create this worktree's own device if it isn't there yet (TASK-0025) and address it BY UDID
        // (TC-70) — a name-based -destination is ambiguous the moment two devices share the name, and
        // xcodebuild then refuses to start before a single test runs.
        let destination = try SimulatorEnsure.destination(for: platform, environment: environment).destination

        // One machine-shape line per run, every platform (TC-69): a hosted VM label can hide two
        // different machines, and the resolved cap is the cheapest proof of which one this is.
        // Native macOS runs in-process, so it prints the shape and says the cap does not apply.
        // The full report is `armador machine` (a CI preamble step); this line renders from the SAME
        // `MachineShape`, so the shape sits in the same log as the lane's durations.
        //
        // A cap that resolves to exactly ONE worker runs DIRECT on the device, not on a clone
        // (TC-74): `-parallel-testing-enabled YES -maximum-parallel-testing-workers 1` runs the same
        // tests serially anyway, so the clone buys nothing — and it is the clone that costs. Creating
        // one makes the lane wait for a fresh device to become ready, which under host load is the
        // stall the watchdog's build arm was killing as a hang (TC-73: the killed clone's
        // `MobileInstallation` log was EMPTY, i.e. it never reached install; on an idle host the same
        // path takes 3 s). It also costs the live output stream, because the clone buffers every test
        // line to the end of the session. Dropping the flags removes both. `--max-workers=0`
        // (auto-size) and 2+ still get clones — and boot them in seconds.
        let requestsParallel = platform != .macOS && !noParallel
        let resolvedCap = resolveWorkerCap(parallel: requestsParallel)
        let runsDirect = requestsParallel && WorkerCap.runsDirectOnDevice(workers: resolvedCap.workers)
        let parallel = requestsParallel && !runsDirect
        let shape = MachineShape.current(environment: environment,
                                         workerCap: runsDirect ? WorkerCap.directOnDevice(resolvedCap) : resolvedCap)
        FileHandle.standardError.write(Data("▶ machine: \(shape.workerSummary)\n".utf8))

        // The other bound this run has, printed beside the worker cap so one log line pair records
        // both (TC-71): the per-test allowances below only bite once a test is EXECUTING, and the
        // failure that costs whole CI builds is an xcodebuild that never gets that far and never exits.
        let watchdogPlan = InactivityWatchdogPlan.resolved(testingTimeout: inactivityTimeout,
                                                           buildingTimeout: inactivityBuildTimeout,
                                                           wallTimeout: wallTimeout,
                                                           collectorTimeout: inactivityCollectorTimeout)
        FileHandle.standardError.write(Data("▶ watchdog: \(watchdogPlan.summary)\n".utf8))

        let invocation = makeInvocation(layout: layout,
                                        destination: destination,
                                        parallel: parallel,
                                        workers: shape.workerCap.workers)
        // The per-test allowances, which bound a test that is EXECUTING rather than a silent host.
        // Printed for the same reason as the two lines above: a bound nobody can read off the log is a
        // bound that gets rediscovered from a red build instead of looked up.
        FileHandle.standardError.write(Data("▶ allowances: \(invocation.allowanceSummary)\n".utf8))
        // The third pre-run line: which per-test cost signal this run asked for. Per-test time is
        // reconstructed nowhere else — `armador machine` says WHICH box you got and CI records the lane's
        // wall time, but nothing recorded where that time went until xcsift's `slow_tests` table did.
        FileHandle.standardError.write(Data("▶ slow tests: \(invocation.slowThresholdSummary)\n".utf8))
        // The fourth pre-run line: whether this run may WRITE a reference image or a HAR fixture. Same
        // rule as the bounds above — a mode nobody can read off the log gets rediscovered from a
        // surprising `git status`.
        let recordingSummary = TestProcessVariables.summary(snapshotRecordMode: recordSnapshots,
                                                            replayRecordMode: recordReplays)
        FileHandle.standardError.write(Data("▶ recording: \(recordingSummary)\n".utf8))

        let rawLog = TestInvocation.rawLogURL(label: label, buildDir: layout.buildDir)

        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: invocation.resultBundle)

        // The two third-party switches with no programmatic equivalent from outside the test process
        // (SnapshotTesting's re-record mode, Replay's record mode). Derived from THIS invocation's flags
        // — never read from the ambient environment — and exported so the spawned xcodebuild injects
        // them into the simulator test process. See `TestProcessVariables`.
        //
        // SET-OR-CLEAR, both names, every run: xcodebuild inherits armador's whole environment, so
        // setting only what a flag asked for left an exported value in a shell or a CI `environment:`
        // block able to rewrite fixtures while this banner said `recording: off` — and left
        // `armador snapshot-record`'s verify pass inheriting the record mode of the record pass it runs
        // in the same process. Clearing is what makes the banner above true.
        TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: recordSnapshots,
                                                                        replayRecordMode: recordReplays))

        // `xcodebuild … 2>&1 | tee <raw>` — capture the exit code but keep going, exactly like the
        // shell's `set +e` section: xcsift still summarizes a failed run.
        var xcodebuildFailure: CommandError?
        // Anything the pipeline throws that is NOT a child's exit code (it could not be spawned). Held,
        // not thrown here, so the run summary below is still written before it propagates — nothing
        // between here and the end of this method exits early (TC-75).
        var pipelineError: (any Error)?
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
        } catch {
            pipelineError = error
        }
        watchdog.stop()

        // Structured summary from the saved log (same input as piping live, minus the blind spot).
        var xcsiftFailure: CommandError?
        do {
            try Shell.pipe("cat", [rawLog.path], into: "xcsift", invocation.xcsiftArguments, echo: false)
        } catch let error as CommandError {
            xcsiftFailure = error
        } catch {
            pipelineError = pipelineError ?? error
        }
        // The second, internal pass: the same saved log as a JSON document, read as DATA for the timing
        // line, the near-allowance warning and the run summary. Its output is never printed.
        let report = XcsiftSummaryPass.read(rawLog: rawLog, arguments: invocation.xcsiftSummaryArguments)

        // The timing line and the near-allowance warning (testing plan items 1 and 3): printed on every
        // run, and neither can change the exit code.
        let elapsed = (clock.now - invocationStart).components
        let timing = TestLaneTiming(label: label,
                                    platform: platform.rawValue,
                                    testTime: report?.testTime,
                                    wallTime: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
        FileHandle.standardError.write(Data("⏱ timing: \(timing.line)\n".utf8))
        let warning = invocation.nearAllowanceCheck.warningLines(for: report).joined(separator: "\n")
        FileHandle.standardError.write(Data("\(warning)\n".utf8))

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

        let (exitCode, watchdogFired) = verdict(watchdog: watchdog,
                                                xcodebuildFailure: xcodebuildFailure,
                                                pipelineError: pipelineError,
                                                xcsiftFailure: xcsiftFailure,
                                                invocation: invocation)
        publishSummary(timing: timing,
                       invocation: invocation,
                       report: report,
                       status: TestLaneStatus(watchdogFired: watchdogFired, exitCode: exitCode),
                       layout: layout)

        if let pipelineError, !watchdogFired, xcodebuildFailure == nil {
            throw pipelineError
        }
        if let exitCode {
            throw ExitCode(exitCode)
        }
        print("✓ tests OK: \(platform.rawValue) \(invocation.scheme)")
    }

    /// The exit code this run ends with, and whether the watchdog is the reason — DECIDED here and thrown
    /// by ``run()`` only after the run summary is written, so a red or killed run publishes its summary
    /// too (TC-75). The order of the checks is the one `run()` always had.
    private func verdict(watchdog: TestWatchdog,
                         xcodebuildFailure: CommandError?,
                         pipelineError: (any Error)?,
                         xcsiftFailure: CommandError?,
                         invocation: TestInvocation) -> (exitCode: Int32?, watchdogFired: Bool) {
        // The WATCHDOG comes first of all (TC-71). Killing xcodebuild leaves a signal-shaped exit code
        // and a truncated log, so every classification below would be a downstream lie: `65` would read
        // as "tests failed" and the 0-test tripwire as "your -only-testing filter is wrong". The
        // distinct code says what actually happened — the host stopped responding — and the evidence
        // for it is already in `build/host-diagnostics-<label>/`.
        if let fired = watchdog.firedVerdict, let line = fired.failureLine {
            FileHandle.standardError.write(Data("\(line) (exit \(InactivityWatchdogPlan.exitCode))\n".utf8))
            return (InactivityWatchdogPlan.exitCode, true)
        }
        // The xcodebuild failure comes next. The 0-test tripwire is about a vacuous exit-0 success
        // (see `somethingRan`), and a failed run has a much better explanation to offer: an
        // `-only-testing` run whose target does not compile writes no `.xcresult` at all, so checking
        // the tripwire first told CI "-only-testing matched 0 tests (filter identifier wrong?)" and
        // buried the compile error — e.g. a broken ApplicationUITests during `test-uitests` pass 1b.
        if let xcodebuildFailure {
            return (xcodebuildFailure.exitCode, false)
        }
        // A pipeline that could not even be spawned: `run()` rethrows the error itself; the `1` is only
        // what the summary's status is computed from.
        if pipelineError != nil {
            return (1, false)
        }
        if invocation.scopesWithOnlyTesting, !somethingRan(bundle: invocation.resultBundle) {
            return (3, false)
        }
        // Last, and it reports xcsift ITSELF failing — not a red suite. The post-pass carries no `-E`, so
        // xcsift exits 0 on a log full of failed tests (verified); the suite's verdict is xcodebuild's
        // `65`, already decided above. That division is deliberate and stays: what makes a lane red is one
        // process's exit code, so no change to xcsift's parsing can ever move a lane's colour — the run
        // summary included, whose status is this same verdict.
        return (xcsiftFailure?.exitCode, false)
    }

    /// Renders the run summary and writes it to `build/TestSummary-<label>.md`, plus the GitHub step
    /// summary when the runner set one (TC-75). Best-effort: it cannot change the exit code.
    private func publishSummary(timing: TestLaneTiming,
                                invocation: TestInvocation,
                                report: XcsiftTestReport?,
                                status: TestLaneStatus,
                                layout: ReleaseLayout) {
        let summary = TestRunSummary(timing: timing,
                                     scheme: invocation.scheme,
                                     status: status,
                                     report: report,
                                     nearAllowance: invocation.nearAllowanceCheck,
                                     slowThreshold: invocation.slowThreshold,
                                     repositoryRoot: layout.root.path)
        // `GITHUB_STEP_SUMMARY` is the one variable read here, and it is a delivery address GitHub's
        // runner sets per step, not a switch anyone exports (see `TestRunSummaryDestinations`).
        let destinations = TestRunSummaryDestinations(label: label,
                                                      buildDir: layout.buildDir,
                                                      environment: ProcessInfo.processInfo.environment)
        TestRunSummaryPublisher.publish(summary.markdown, to: destinations)
    }

    /// The cap plus the machine shape it came from. Native macOS tests run in-process — no simulator
    /// clones, so no parallel flags or worker cap; `--no-parallel` opts a simulator suite out of
    /// clones too (visionOS XCUITest — see the flag). Both still report the machine.
    ///
    /// A third route to the same run mode is decided by the CALLER of this method rather than here,
    /// because it needs the resolved number: a cap of exactly one worker (TC-74). This method still
    /// resolves it normally so the bounds that produced the `1` stay in the banner.
    private func resolveWorkerCap(parallel: Bool) -> WorkerCap.Resolution {
        guard parallel else {
            let reason = platform == .macOS ? "native macOS, in-process" : "--no-parallel, direct on device"
            return WorkerCap.notApplicable(reason: reason,
                                           performanceCores: SystemInfo.performanceCores,
                                           memoryBytes: SystemInfo.memoryBytes)
        }
        return WorkerCap.resolution(override: maxWorkers,
                                    performanceCores: SystemInfo.performanceCores,
                                    memoryBytes: SystemInfo.memoryBytes)
    }

    /// `destination` is already UDID-based for a simulator (TC-70), resolved by `SimulatorEnsure`
    /// in ``run()`` so the device is known to exist before xcodebuild is asked to address it.
    private func makeInvocation(layout: ReleaseLayout,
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
            defaultAllowance: defaultAllowance ?? TestInvocation.defaultAllowanceSeconds,
            maximumAllowance: maxAllowance ?? TestInvocation.maximumAllowanceSeconds,
            slowThreshold: slowThreshold,
            // Verbatim, in the order they were typed: this command adds no `-only-testing:` and no
            // `-skip-testing:` of its own, because it knows of no suite to add one for.
            extraArguments: xcodebuildArguments
        )
    }

    /// Tripwire: an `-only-testing` run that executed 0 tests means the filter matched nothing — a
    /// vacuous exit-0 "success" (the Swift-Testing nested-suite identifier trap). Exit 3, like the shell
    /// — decided by the caller, which writes the run summary before it exits.
    private func somethingRan(bundle: URL) -> Bool {
        let summary = try? Shell.run("xcrun",
                                     ["xcresulttool", "get", "test-results", "summary", "--path", bundle.path],
                                     echo: false)
        let total = summary.flatMap { TestResultsSummary.totalTestCount(fromJSON: Data($0.utf8)) }
        guard let total, total > 0 else {
            FileHandle.standardError.write(Data(
                "❌ -only-testing matched 0 tests — nothing ran (filter identifier wrong?).\n".utf8
            ))
            return false
        }
        return true
    }
}
