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
//  the timing line, the near-allowance warning, the run's record (`build/TestRun-<label>.json`, stamped
//  with the session id — `TestSession`) and the Markdown run summary rendered from it
//  (`build/TestSummary-<label>.md`, plus `$GITHUB_STEP_SUMMARY` on GitHub). The timing line's test time
//  is read from the `.xcresult` first (`XcresultTestSpanPass`), xcsift's `test_time` only as the
//  fallback. xcsift's `flaky_tests` is checked against the bundle's attempts (`XcresultTestCasesPass`,
//  TC-104). The summary's counts and Failed table come from that same bundle read (TC-106), xcsift's
//  only when the bundle is unreadable, marked as such; the build-error list stays xcsift's. None of
//  these can change the exit code (TC-75).
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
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

    // Each of the three options below replaces an environment variable of the same meaning (owner
    // decision: "env vars go always tied to hidden forgettable problems"). They are all OPTIONAL with
    // no default value, so the constant default lives in one place — `TestInvocation` — and the banner
    // can say which numbers a flag moved and which are the constants. `0` keeps the semantics the
    // retired variables had: auto-size, or disarm.
    //
    // There is no whole-run bound here any more: the inactivity watchdog and its `--inactivity-*` /
    // `--wall-timeout` options were removed (owner decision, 2026-09-26 — TC-97), and a lane that never
    // exits is bounded by each CI service's own step/workflow timeout instead.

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
    /// not the standing explanation (TC-96). Direct-on-device (no clone) is how the pre-ADR-0022
    /// `run_uitest_visionos` / `armador uitest` always ran them.
    @Flag(name: .customLong("no-parallel"), help: "Test directly on the destination device (no simulator clones).")
    var noParallel: Bool = false

    /// The ONLY activation for the runner-local results archive (TC-50) — no env sniffing, no
    /// destination knob: who archives, and where, is readable off the command line plus this help
    /// text. The mise suite shims forward the token; the CI workflows pass it explicitly.
    @Flag(name: .customLong("archive-results"),
          help: "Archive this run's TestResults-<label>.xcresult, log and summary to ~/ci-results/exampleapp (7-day retention).")
    var archiveResults: Bool = false

    @Argument(parsing: .allUnrecognized,
              help: "Extra xcodebuild arguments (e.g. -only-testing:…, -retry-tests-on-failure).")
    var xcodebuildArguments: [String] = []

    /// Every numeric option rejects a negative value, loudly, before the run starts.
    ///
    /// `--max-workers=-1` used to silently drop the memory-aware cap and `--default-allowance=-5
    /// --max-allowance=-5` silently produced `-test-timeouts-enabled NO`, which is the shape of the
    /// 2026-07-07 CI outage. One rule for every numeric option (review finding 9.5): a negative is a
    /// typo, and a typo fails the invocation instead of disarming a bound. `0` keeps its documented
    /// meaning on each option — auto-size, or deliberately off.
    ///
    /// Only the `--flag=-1` spelling ever reached here; `--flag -1` fails inside ArgumentParser as a
    /// missing value.
    func validate() throws {
        let message = NumericOptionValidation.firstNegativeValueMessage([
            (flag: "--slow-threshold", value: slowThreshold),
            (flag: "--max-workers", value: maxWorkers.map(Double.init)),
            (flag: "--default-allowance", value: defaultAllowance),
            (flag: "--max-allowance", value: maxAllowance)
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
        // The record's UTC start, on the wall clock (the durations above stay monotonic).
        let startedAt = Date()
        let layout = ReleaseLayout.fromEnvironment()
        // The session this run's record belongs to — the CI run on GitHub, else `build/TestSession.json`,
        // else a fresh id (`TestSession` holds the rules). Read once, before anything can move the file.
        let processEnvironment = ProcessInfo.processInfo.environment
        let session = TestSessionStore(buildDir: layout.buildDir).resolveSessionID(environment: processEnvironment)
        ArmadorLog.diagnostics.info("▶ session: \(session.id) (\(session.source.summary))")
        // The Xcode comes first of everything: `xcodebuild`, the `simctl` behind the destination and
        // `xcresulttool` are all one toolchain's because the branch pins it in mise.toml [env] and
        // every child inherits it. Printed as the first banner line, beside the machine shape — which
        // Xcode rendered a lane is as much a fact about the run as which VM did. (The pin itself is
        // VERIFIED against what that Xcode reports by `armador machine`, the preamble step both CI
        // services run before this one.)
        let (developerDirectory, environment) = try ToolchainEnvironment.resolve()
        // Create this worktree's own device if it isn't there yet (TASK-0025) and address it BY UDID
        // (TC-70) — a name-based -destination is ambiguous the moment two devices share the name, and
        // xcodebuild then refuses to start before a single test runs.
        let resolvedDestination = try SimulatorEnsure.destination(for: platform, environment: environment)
        let destination = resolvedDestination.destination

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
        // stall the (since removed) inactivity watchdog's build arm used to kill as a hang (TC-73: the
        // killed clone's `MobileInstallation` log was EMPTY, i.e. it never reached install; on an idle
        // host the same path takes 3 s). It also costs the live output stream, because the clone buffers every test
        // line to the end of the session. Dropping the flags removes both. `--max-workers=0`
        // (auto-size) and 2+ still get clones — and boot them in seconds.
        let requestsParallel = platform != .macOS && !noParallel
        let resolvedCap = resolveWorkerCap(parallel: requestsParallel)
        let runsDirect = requestsParallel && WorkerCap.runsDirectOnDevice(workers: resolvedCap.workers)
        let parallel = requestsParallel && !runsDirect
        let shape = MachineShape.current(environment: environment,
                                         workerCap: runsDirect ? WorkerCap.directOnDevice(resolvedCap) : resolvedCap)
        ArmadorLog.diagnostics.info("▶ machine: \(shape.workerSummary)")
        // A direct simulator run boots its own device before xcodebuild starts (2026-09-30): xcodebuild
        // shuts down a device it booted itself, and that shutdown leaves `SIGTERM_TIMEOUT` crash
        // reports behind; a device it finds booted it leaves running. Clone runs are xcodebuild's own.
        if TestDeviceBootPolicy.preBoots(platform: platform, parallel: parallel),
           let udid = resolvedDestination.udid {
            try preBootDevice(udid: udid, environment: environment, developerDirectory: developerDirectory)
        }

        let invocation = makeInvocation(layout: layout,
                                        destination: destination,
                                        parallel: parallel,
                                        workers: shape.workerCap.workers)
        // The per-test allowances, which bound a test that is EXECUTING rather than a silent host.
        // Printed for the same reason as the machine line above: a bound nobody can read off the log is
        // a bound that gets rediscovered from a red build instead of looked up. These bound only a test
        // that is executing; a run that never gets that far is bounded by the CI service's own timeout.
        ArmadorLog.diagnostics.info("▶ allowances: \(invocation.allowanceSummary)")
        // The third pre-run line: which per-test cost signal this run asked for. Per-test time is
        // reconstructed nowhere else — `armador machine` says WHICH box you got and CI records the lane's
        // wall time, but nothing recorded where that time went until xcsift's `slow_tests` table did.
        ArmadorLog.diagnostics.info("▶ slow tests: \(invocation.slowThresholdSummary)")
        // The fourth pre-run line: whether this run may WRITE a reference image or a HAR fixture. Same
        // rule as the bounds above — a mode nobody can read off the log gets rediscovered from a
        // surprising `git status`.
        let recordingSummary = TestProcessVariables.summary(snapshotRecordMode: recordSnapshots,
                                                            replayRecordMode: recordReplays)
        ArmadorLog.diagnostics.info("▶ recording: \(recordingSummary)")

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
        do {
            try Shell.pipe("xcodebuild",
                           invocation.xcodebuildArguments,
                           into: "tee",
                           [rawLog.path])
        } catch let error as CommandError {
            xcodebuildFailure = error
        } catch {
            pipelineError = error
        }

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
        // Test time: the `.xcresult`'s testing span first, xcsift's `test_time` as the fallback (TC-75
        // gap 4 — on CI xcsift reported none). The read is bounded and best-effort; see the pass.
        let timing = TestLaneTiming(label: label,
                                    platform: platform.rawValue,
                                    xcresultTestTime: XcresultTestSpanPass.read(bundle: invocation.resultBundle),
                                    xcsiftTestTime: report?.testTime,
                                    wallTime: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
        ArmadorLog.diagnostics.info("⏱ timing: \(timing.line)")
        // A `⚠︎` report is a warning (and its indented test lines ride in the same message); the
        // `▶`/`✓` "nothing near the allowance" answers are plain information.
        let nearAllowanceLines = invocation.nearAllowanceCheck.warningLines(for: report)
        let nearAllowanceLevel: Logger.Level = nearAllowanceLines.first?.hasPrefix("⚠︎") == true ? .warning : .info
        ArmadorLog.diagnostics.log(level: nearAllowanceLevel, "\(nearAllowanceLines.joined(separator: "\n"))")

        let exitCode = verdict(xcodebuildFailure: xcodebuildFailure,
                               pipelineError: pipelineError,
                               xcsiftFailure: xcsiftFailure,
                               invocation: invocation)
        let context = TestRunContext(sessionID: session.id,
                                     startedAt: startedAt,
                                     endedAt: Date(),
                                     testPlan: invocation.testPlan,
                                     ci: TestRunRecord.CIRun(environment: processEnvironment))
        publishSummary(timing: timing,
                       invocation: invocation,
                       report: report,
                       status: TestLaneStatus(exitCode: exitCode),
                       context: context)

        // Runner-local archive of THIS run's bundle, log and summary (TC-50, TC-75) — AFTER the summary
        // is written, so the archive holds this run's summary and not the previous one's, and before any
        // exit path, so a red run is archived too; best-effort, it can never change the exit code below.
        ResultsArchive.perform(ResultsArchivePlan(
            requested: archiveResults,
            environment: environment,
            label: label,
            buildDir: layout.buildDir,
            homeDirectory: FileManager.default.homeDirectoryForCurrentUser,
            now: Date()
        ))

        if let pipelineError, xcodebuildFailure == nil {
            throw pipelineError
        }
        if let exitCode {
            throw ExitCode(exitCode)
        }
        ArmadorLog.output.info("✓ tests OK: \(platform.rawValue) \(invocation.scheme)")
    }

    /// The exit code this run ends with — DECIDED here and thrown by ``run()`` only after the run
    /// summary is written, so a red run publishes its summary too (TC-75). The order of the checks is
    /// the one `run()` always had.
    private func verdict(xcodebuildFailure: CommandError?,
                         pipelineError: (any Error)?,
                         xcsiftFailure: CommandError?,
                         invocation: TestInvocation) -> Int32? {
        // The xcodebuild failure comes first. The 0-test tripwire is about a vacuous exit-0 success
        // (see `somethingRan`), and a failed run has a much better explanation to offer: an
        // `-only-testing` run whose target does not compile writes no `.xcresult` at all, so checking
        // the tripwire first told CI "-only-testing matched 0 tests (filter identifier wrong?)" and
        // buried the compile error — e.g. a broken ApplicationUITests during `test-uitests` pass 1b.
        if let xcodebuildFailure {
            return xcodebuildFailure.exitCode
        }
        // A pipeline that could not even be spawned: `run()` rethrows the error itself; the `1` is only
        // what the summary's status is computed from.
        if pipelineError != nil {
            return 1
        }
        if invocation.scopesWithOnlyTesting, !somethingRan(bundle: invocation.resultBundle) {
            return 3
        }
        // Last, and it reports xcsift ITSELF failing — not a red suite. The post-pass carries no `-E`, so
        // xcsift exits 0 on a log full of failed tests (verified); the suite's verdict is xcodebuild's
        // `65`, already decided above. That division is deliberate and stays: what makes a lane red is one
        // process's exit code, so no change to xcsift's parsing can ever move a lane's colour — the run
        // summary included, whose status is this same verdict.
        return xcsiftFailure?.exitCode
    }

    /// Reads the bundle's attempts, prints what they say, then builds the run's record and writes it to
    /// `build/TestRun-<label>.json`, and its Markdown rendering to `build/TestSummary-<label>.md`, plus
    /// the GitHub step summary when the runner set one. Best-effort: it cannot change the exit code.
    private func publishSummary(timing: TestLaneTiming,
                                invocation: TestInvocation,
                                report: XcsiftTestReport?,
                                status: TestLaneStatus,
                                context: TestRunContext) {
        // The same layout `run()` resolved: `MISE_PROJECT_ROOT`, read again rather than passed down.
        let layout = ReleaseLayout.fromEnvironment()
        // The bundle's own record of attempts: xcsift's `flaky_tests` checked against it (TC-104 — an
        // expected failure is not a retry). The read is bounded and best-effort, and prints only when
        // there is something to say.
        // The same one tree read gives the summary its counts and Failed table (TC-106); `nil` falls
        // back to xcsift's, marked as such.
        let bundleTestCases = XcresultTestCasesPass.read(bundle: invocation.resultBundle)
        let flaky = FlakyTestReconciliation(xcsiftFlakyTests: report?.flakyTests ?? [], bundle: bundleTestCases)
        // A confirmed or unconfirmed flaky test (`⚠︎ flaky:`) is a warning; `▶ not flaky:` is information.
        for line in flaky.lines {
            ArmadorLog.diagnostics.log(level: line.hasPrefix("⚠︎") ? .warning : .info, "\(line)")
        }
        let summary = TestRunSummary(timing: timing,
                                     scheme: invocation.scheme,
                                     status: status,
                                     report: report,
                                     nearAllowance: invocation.nearAllowanceCheck,
                                     slowThreshold: invocation.slowThreshold,
                                     repositoryRoot: layout.root.path,
                                     flaky: flaky,
                                     bundle: bundleTestCases,
                                     context: context)
        // `GITHUB_STEP_SUMMARY` is a delivery address GitHub's runner sets per step, not a switch anyone
        // exports (see `TestRunSummaryDestinations`); the `GITHUB_*` run variables in the record's `ci`
        // are facts about where the run happened, read and never acted on.
        let destinations = TestRunSummaryDestinations(label: label,
                                                      buildDir: layout.buildDir,
                                                      environment: ProcessInfo.processInfo.environment)
        TestRunSummaryPublisher.publish(summary.record, to: destinations)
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

    /// Boot the direct run's device through the one bounded boot (`SimulatorBoot`, TC-114) and say in
    /// the run header whether this run booted it or found it booted. A boot failure throws, which is
    /// fatal for the run — nothing has been started yet, so there is no summary to write. The device
    /// is never shut down afterwards.
    private func preBootDevice(udid: String,
                               environment: [String: String],
                               developerDirectory: DeveloperDirectory) throws {
        let target = try SimulatorList.target(for: platform, environment: environment)
        let outcome = try SimulatorBoot.bootAndWait(udid: udid, target: target, developerDirectory: developerDirectory)
        let state = outcome == .alreadyBooted ? "was already booted" : "booted before the run"
        ArmadorLog.diagnostics.info("▶ device: \(state) (\(TestDeviceBootPolicy.reason))")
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
            ArmadorLog.diagnostics.error("❌ -only-testing matched 0 tests — nothing ran (filter identifier wrong?).")
            return false
        }
        return true
    }
}
