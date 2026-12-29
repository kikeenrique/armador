//
//  TestCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test` — the one `xcodebuild test` chokepoint (ADR-0003). xcodebuild streams raw through
//  `tee`, so a killed run still leaves its log; xcsift reads the saved log afterwards, because it prints
//  nothing until its input closes. specs/build-and-commands.md § `armador test` — options, banner, exit
//  codes, and § After every run: the timing line, the near-allowance warning, the run summary.

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

struct TestCommand: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test",
        abstract: "Run tests for one platform (xcodebuild test | tee, then xcsift on the saved log).",
        discussion: """
        With -testPlan <Plan> forwarded, the plan owns the run's tuning: parallelism ("Execute in \
        parallel" per target), the test timeouts and both allowances, and diagnostics collection. \
        armador then writes none of -parallel-testing-enabled, -maximum-parallel-testing-workers, \
        -test-timeouts-enabled, the allowance flags or -collect-test-diagnostics — except for an \
        option typed here (--max-workers, --no-parallel, --default-allowance, --max-allowance), \
        which overrides the plan. Without -testPlan, armador's defaults below apply.
        """
    )

    @Argument(.test, "Platform to test on")
    var platform: Platform

    @Argument(help: "Scheme to test (default: the <app>-Workspace scheme, on every platform).")
    var scheme: String?

    @Option(name: .long, help: "Result-bundle label: build/TestResults-<label>.xcresult (empty → TestResults.xcresult).")
    var label: String = ""

    /// The default lives on `TestInvocation.slowTestThresholdSeconds`.
    @Option(name: .customLong("slow-threshold"),
            help: "Seconds above which a test is listed in the xcsift summary's slow_tests table; 0 omits the listing.")
    var slowThreshold: Double = TestInvocation.slowTestThresholdSeconds

    // MARK: - Machine + timeout options

    // Options, never environment variables, so `--help` and the banner show every bound
    // (testing-strategy.md § Tuning flags, not environment variables). They have no default value, so
    // the constants live once in `TestInvocation` and the banner can tell a typed value from a default.

    /// `0` lets xcodebuild auto-size (no `-maximum-parallel-testing-workers` flag); unpassed resolves
    /// the memory-aware cap in `WorkerCap` — or, with `-testPlan`, leaves parallelism to the plan.
    @Option(name: .customLong("max-workers"),
            help: """
            Parallel simulator clones; 0 lets xcodebuild auto-size, 1 runs direct on the device. \
            Default: the memory-aware cap; with -testPlan, the plan's setting (this overrides it).
            """)
    var maxWorkers: Int?

    /// `0` omits `-default-test-execution-time-allowance`.
    @Option(name: .customLong("default-allowance"),
            help: """
            Seconds for -default-test-execution-time-allowance; 0 omits it. Default: 120; with \
            -testPlan, the plan's value (this overrides it).
            """)
    var defaultAllowance: Double?

    /// `0` omits `-maximum-test-execution-time-allowance`.
    @Option(name: .customLong("max-allowance"),
            help: """
            Seconds for -maximum-test-execution-time-allowance; 0 omits it. Default: 300; with \
            -testPlan, the plan's value (this overrides it).
            """)
    var maxAllowance: Double?

    // MARK: - Recording

    // Modes, not selections: armador names no suite, so which fixture a mode reaches is the caller's
    // `-only-testing:` (`WrapperHasNoProjectKnowledgeTests`; specs/build-and-commands.md § Recording flags).

    /// swift-snapshot-testing's re-record switch. The library reads it only from the test process's
    /// environment, so armador sets the variable itself (`TestProcessVariables`).
    @Option(name: .customLong("record-snapshots"),
            help: "Snapshot reference policy: never | missing | failed | all. Sets the tool's variable internally.")
    var recordSnapshots: SnapshotRecordMode?

    /// Replay's record mode (`ReplayRecordMode`), set the same way: its trait takes no `record:`.
    ///
    /// Unpassed means Replay's default, playback, where a missing archive fails. `once` records only
    /// what is missing; `rewrite` overwrites every archive the run reaches, so it wants an
    /// `-only-testing:` beside it.
    @Option(name: .customLong("record-replays"),
            help: "Record Replay HAR fixtures: none | once | rewrite. Sets the tool's variable internally.")
    var recordReplays: ReplayRecordMode?

    /// Runs on the destination device itself: on a clone, the visionOS XCUITest host dies before it
    /// finishes bootstrapping (reference/gotchas.md § UI-automate the visionOS sim with XCUITest, not AXe).
    @Flag(name: .customLong("no-parallel"),
          help: "Test directly on the destination device (no simulator clones); with -testPlan, overrides the plan.")
    var noParallel: Bool = false

    /// The only switch for the runner-local results archive, so who archives is readable off the
    /// command line (specs/build-and-commands.md § Runner-local results archive).
    @Flag(name: .customLong("archive-results"),
          help: "Archive this run's TestResults-<label>.xcresult, log and summary to ~/ci-results/<app name> (7-day retention).")
    var archiveResults: Bool = false

    /// How the xcodebuild line is launched (`XcodebuildRoute`): `direct` by default
    /// (`XcodebuildRoute.testDefault`), or `via-tuist` — `tuist xcodebuild`, for Tuist's test insights.
    @Option(name: .customLong("xcodebuild"), help: XcodebuildRoute.testHelp)
    var route: XcodebuildRoute = .testDefault

    // MARK: - Device

    /// The iOS device the run lands on — a destination, like the platform, not a tuning option
    /// (`TestDevice`). Unpassed is the canonical iPhone; refused off iOS. Its label suffix: `runLabel`.
    @Option(name: .customLong("device"), help: "iOS device: iphone (default) | ipad | duo-cover | duo-inner; suffixes --label.")
    var device: TestDevice?

    // MARK: - Build once, test elsewhere

    // Two halves of one run, for two machines (specs/build-and-commands.md § Build once, test elsewhere).

    /// `xcodebuild build-for-testing -testProductsPath <path>`: build only.
    @Flag(name: .customLong("build-for-testing"),
          help: "Build the test products only, into --test-products <path>.xctestproducts (runs no test).")
    var buildForTesting: Bool = false

    /// `xcodebuild test-without-building -testProductsPath <path>`: run only, from a built bundle.
    @Flag(name: .customLong("without-building"),
          help: "Run the tests in --test-products <path>.xctestproducts without building (needs no workspace).")
    var withoutBuilding: Bool = false

    @Option(name: .customLong("test-products"),
            help: """
            The .xctestproducts bundle --build-for-testing writes or --without-building reads \
            (relative: to the repository root).
            """)
    var testProducts: String?

    /// CI's warning gate: an incremental build prints no warning for a file it does not recompile, so a
    /// re-run of a red build-for-testing over an unchanged file would be green (`XcodebuildClean`).
    @Flag(name: .customLong("clean"),
          help: "Clean the workspace's targets for the destination first, so every warning is printed again.")
    var clean: Bool = false

    @Argument(parsing: .allUnrecognized,
              help: """
              Extra xcodebuild arguments, forwarded verbatim (e.g. -testPlan <Plan>, -only-testing:…). A flag \
              that repeats or retries tests (-retry-tests-on-failure, -run-tests-until-failure, \
              -test-iterations, -test-repetition-relaunch-enabled) is refused with exit 64.
              """)
    var xcodebuildArguments: [String] = []

    /// Refuses a platform the scheme does not build for first, before any build or simulator work; with no
    /// scheme given, the default scheme decides.
    ///
    /// Rejects a negative value on every numeric option before the run starts: a negative is a typo,
    /// and a typo must fail the run rather than disarm a bound. `0` keeps its documented meaning.
    ///
    /// Only the `--flag=-1` spelling reaches here; `--flag -1` fails inside ArgumentParser as a
    /// missing value.
    ///
    /// A forwarded flag that repeats or retries tests (`TestRetryArguments`) stops the run here, with
    /// exit 64, as the missing capture configuration does.
    func validate() throws {
        try platform.requireDeclared(scheme: scheme)
        let message = NumericOptionValidation.firstNegativeValueMessage([
            (flag: "--slow-threshold", value: slowThreshold),
            (flag: "--max-workers", value: maxWorkers.map(Double.init)),
            (flag: "--default-allowance", value: defaultAllowance),
            (flag: "--max-allowance", value: maxAllowance)
        ])
        if let message {
            throw ValidationError(message)
        }
        if case let .failure(error) = buildMode(root: ReleaseLayout.fromEnvironment().root) {
            throw ValidationError(error.message)
        }
        if let refusal = device?.refusal(platform: platform) {
            throw ValidationError(refusal)
        }
        if let refusal = TestRetryArguments.refusal(arguments: xcodebuildArguments) {
            ArmadorLog.diagnostics.error("✗ \(refusal)")
            throw ExitCode(64)
        }
        try validateScreenCapture()
    }

    func run() async throws {
        let narrowed = try narrowedToPlanTargets(root: ReleaseLayout.fromEnvironment().root)
        // The added selectors follow the caller's arguments.
        let added = Array(narrowed.xcodebuildArguments.dropFirst(xcodebuildArguments.count))
        try await narrowed.runTests(addedSelectors: added)
    }

    /// The run itself, on the arguments ``narrowedToPlanTargets(root:)`` settled, `addedSelectors` being
    /// the ones armador added.
    private func runTests(addedSelectors: [String]) async throws {
        // The wall time covers the whole invocation, on a monotonic clock so a clock adjustment
        // cannot move it.
        let clock = ContinuousClock()
        let invocationStart = clock.now
        // The record's UTC start, on the wall clock.
        let startedAt = Date()
        let layout = ReleaseLayout.fromEnvironment()
        // A macOS UI run on a locked or sleeping Mac, or beside a runner an earlier run left, would fail
        // every test after its timeout, a macOS snapshot run on a display of scale 1 would compare blurred
        // pictures, and a UITests plan without the configuration armador selects would fail after the
        // device is booted, so all stop here, before anything is built or booted; a UI run that may start
        // keeps the display awake until it ends. The plan is read once, for the configuration check and for
        // the device boot below.
        let planFile = forwardedPlanFile(root: layout.root)
        let (mode, displayAssertion) = try await preflightedBuildMode(root: layout.root, planFile: planFile)
        defer { releaseDisplayAssertion(displayAssertion) }
        // Read once, before anything can move `build/TestSession.json` (`TestSession` holds the rules).
        let processEnvironment = ProcessInfo.processInfo.environment
        let session = TestSessionStore(buildDir: layout.buildDir).resolveSessionID(environment: processEnvironment)
        ArmadorLog.diagnostics.info("▶ session: \(session.id) (\(session.source.summary))")
        // The pinned Xcode first: every child below is that one toolchain's
        // (specs/build-and-commands.md § The Xcode pin: `xcode-pin` and `xcode-locate`).
        let (developerDirectory, toolchainEnvironment) = try ToolchainEnvironment.resolve()
        // `--device` swaps the simulator the arms below resolve, in this value only: nothing is exported.
        let environment = try deviceEnvironment(over: toolchainEnvironment)
        // This worktree's own device, addressed by UDID: a name-based destination is ambiguous as soon
        // as two devices share the name, and xcodebuild then refuses to start.
        let resolvedDestination = try await SimulatorEnsure.destination(for: platform, environment: environment)

        // With `-testPlan`, only the typed tuning options are written over the plan's settings.
        let typedOptions = typedTuningOptions
        let (parallel, shape) = resolveParallelism(typedOptions: typedOptions, environment: environment)
        ArmadorLog.diagnostics.info("▶ machine: \(shape.workerSummary)")
        // A build-for-testing run has no device to boot.
        if mode.runsTests {
            try await prepareDevice(udid: resolvedDestination.udid,
                                    requestsClones: parallel,
                                    use: deviceUse(typedOptions: typedOptions, planFile: planFile),
                                    environment: environment,
                                    developerDirectory: developerDirectory)
        }

        let invocation = makeInvocation(layout: layout,
                                        destination: resolvedDestination.destination,
                                        parallel: parallel,
                                        workers: shape.workerCap.workers,
                                        explicitOptions: typedOptions)
        // Every bound and mode is printed before the run, so a log answers which ones applied.
        ArmadorLog.diagnostics.info("▶ mode: \(mode.summary)")
        ArmadorLog.diagnostics.info("▶ allowances: \(invocation.allowanceSummary)")
        ArmadorLog.diagnostics.info("▶ slow tests: \(invocation.slowThresholdSummary)")
        let recordingSummary = TestProcessVariables.summary(snapshotRecordMode: recordSnapshots,
                                                            replayRecordMode: recordReplays)
        ArmadorLog.diagnostics.info("▶ recording: \(recordingSummary)")
        logRouteAndScreenCapture()

        let rawLog = TestInvocation.rawLogURL(label: runLabel, buildDir: layout.buildDir)

        try FileManager.default.createDirectory(at: layout.buildDir, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: invocation.resultBundle)
        try await prepareBuild(for: invocation)

        // Set or clear the recording variables and the Duo display on every run, from this invocation's
        // flags only: xcodebuild inherits armador's environment, so an exported value could otherwise
        // record while the banner says `recording: off`, snapshot-record's verify pass would inherit its
        // record pass's mode, and a Duo run would inherit another run's display.
        TestProcessVariables.apply(TestProcessVariables.environmentPlan(snapshotRecordMode: recordSnapshots,
                                                                        replayRecordMode: recordReplays,
                                                                        duoDisplay: device?.duoDisplay))

        // A failed test line is recorded, not thrown: xcsift still summarises a failed run.
        let testLine = await runTestLine(invocation: invocation, rawLog: rawLog)
        let xcodebuildFailure = testLine.failure
        var pipelineError = testLine.pipelineError

        // Both xcsift passes read the log up to xcodebuild's terminal marker and, after it, only the
        // results a parallel run prints for its clones (`XcodebuildOutputBoundary`): under via-tuist,
        // Tuist's `--verbose` lines follow the marker too. A build-for-testing run also holds back the one
        // warning armador lets through (`AssetCatalogTraitSetWarning`). The saved log itself stays whole.
        let letThrough = LetThroughWarnings()
        var xcsiftFailure: CommandError?
        do {
            try await printXcsiftSummary(invocation: invocation, rawLog: rawLog, letThrough: letThrough)
        } catch let error as CommandError {
            xcsiftFailure = error
        } catch {
            pipelineError = pipelineError ?? error
        }
        // The second pass reads the same log as JSON data; its output is never printed.
        let report = await XcsiftSummaryPass.read(rawLog: rawLog, invocation: invocation)

        // Printed on every run; neither line can change the exit code.
        let elapsed = (clock.now - invocationStart).components
        let timing = await TestLaneTiming(label: runLabel,
                                          platform: platform.rawValue,
                                          xcresultTestTime: XcresultTestSpanPass.read(bundle: invocation.resultBundle,
                                                                                      mode: mode),
                                          xcsiftTestTime: report?.testTime,
                                          wallTime: Double(elapsed.seconds) + Double(elapsed.attoseconds) / 1e18)
        ArmadorLog.diagnostics.info("⏱ timing: \(timing.line)")
        // One read of the bundle's test tree serves the near-allowance check and the run summary below.
        let readings = await TestRunReadings.read(report: report,
                                                  bundle: invocation.resultBundle,
                                                  rawLog: rawLog,
                                                  letThroughWarnings: letThrough.lines)
        printNearAllowance(invocation: invocation, readings: readings)

        let exitCode = await verdict(xcodebuildFailure: xcodebuildFailure,
                                     pipelineError: pipelineError,
                                     xcsiftFailure: xcsiftFailure,
                                     invocation: invocation,
                                     addedSelectors: addedSelectors)
        let context = TestRunContext(sessionID: session.id,
                                     startedAt: startedAt,
                                     endedAt: Date(),
                                     testPlan: invocation.testPlan,
                                     ci: TestRunRecord.CIRun(environment: processEnvironment),
                                     buildOnly: !invocation.mode.runsTests)
        publishSummary(timing: timing,
                       invocation: invocation,
                       readings: readings,
                       status: TestLaneStatus(exitCode: exitCode),
                       context: context)

        // After the summary is written, so the archive holds this run's, and before any exit path, so a
        // red run is archived too. Best-effort: it cannot change the exit code.
        ResultsArchive.perform(ResultsArchivePlan(
            requested: archiveResults,
            environment: environment,
            label: runLabel,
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
        ArmadorLog.output.info("\(successLine(for: invocation))")
    }

    /// The printed xcsift pass over the saved log, then, green or red, the warning it let through, if any.
    private func printXcsiftSummary(invocation: TestInvocation,
                                    rawLog: URL,
                                    letThrough: LetThroughWarnings) async throws {
        defer {
            if let notice = AssetCatalogTraitSetWarning.notice(for: letThrough.lines) {
                ArmadorLog.diagnostics.warning("\(notice)")
            }
        }
        try await Shell.pipe("cat",
                             [rawLog.path],
                             into: "xcsift",
                             invocation.xcsiftArguments,
                             lineFilter: invocation.xcsiftLineFilter(recordingIn: letThrough),
                             echo: false)
    }

    /// The exit code this run ends with, decided here and thrown by ``runTests()`` only after the run summary
    /// is written, so a red run publishes its summary too.
    private func verdict(xcodebuildFailure: CommandError?,
                         pipelineError: (any Error)?,
                         xcsiftFailure: CommandError?,
                         invocation: TestInvocation,
                         addedSelectors: [String]) async -> Int32? {
        // The xcodebuild failure comes before the 0-test tripwire: a target that does not compile writes
        // no `.xcresult`, so the tripwire would bury the compile error under "matched 0 tests".
        if let xcodebuildFailure {
            return xcodebuildFailure.exitCode
        }
        // A pipeline that could not even be spawned: `runTests()` rethrows the error itself; the `1` is only
        // what the summary's status is computed from.
        if pipelineError != nil {
            return 1
        }
        if invocation.scopesWithOnlyTesting,
           await !somethingRan(bundle: invocation.resultBundle, addedSelectors: addedSelectors) {
            return 3
        }
        // A running mode: xcsift itself failing, not a red suite — its post-pass carries no `-E`, so a
        // lane's colour is xcodebuild's exit code alone. Build-for-testing: also a warning in the build
        // log, which its `-W -E` post-pass turns into a non-zero exit (`TestInvocation.xcsiftArguments`).
        return xcsiftFailure?.exitCode
    }

    /// Tripwire: an `-only-testing` run that executed 0 tests means the filter matched nothing — a
    /// vacuous exit-0 "success" (a nested Swift Testing suite named without its parent). The caller
    /// exits 3 after writing the run summary. `addedSelectors` decides which line says so
    /// (`PlanTargetSelection.nothingRanLine(added:)`).
    private func somethingRan(bundle: URL, addedSelectors: [String]) async -> Bool {
        let summary = try? await Shell.run("xcrun",
                                           ["xcresulttool", "get", "test-results", "summary", "--path", bundle.path],
                                           echo: false,
                                           stream: false)
        let total = summary.flatMap { TestResultsSummary.totalTestCount(fromJSON: Data($0.utf8)) }
        guard let total, total > 0 else {
            ArmadorLog.diagnostics.error("\(PlanTargetSelection.nothingRanLine(added: addedSelectors))")
            return false
        }
        return true
    }
}
