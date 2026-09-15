//
//  InactivityWatchdogPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  How long `armador test` lets xcodebuild go SILENT before it decides the host, not the suite, has
//  died (TC-71). The per-test allowances armador already passes
//  (`-default-test-execution-time-allowance 120 -maximum-test-execution-time-allowance 300`) only
//  bite once a test is *executing*; they are blind to the failure this plan bounds — the app-host
//  launch that comes back POSIX 64 *"Host is down … The system shell probably crashed"*, after which
//  xcodebuild neither runs a test nor exits (TC-33, 2026-09-08: 22 min 27 s of silence on Codemagic
//  `test-visionos`, ended only by a manual cancel, 0 artefacts collected).
//
//  TWO thresholds, because the two phases of one invocation have different legitimate silences:
//
//  - **building** — xcodebuild is compiling. It emits a line per task, so silence here is short by
//    construction. **The watchdog measures SILENCE, not step duration**, so the threshold only has to
//    clear the worst gap between two consecutive output lines, not the length of the slowest step.
//    Measured across 2026-09-08's CI logs including the slow VM (`test-visionos`, commit 22ae60a4):
//    the worst healthy gap between two xcodebuild lines inside a compile phase was **22 s**
//    (13:02:56.123 → 13:03:18.416); at the slow VM's ≈2.5× that is ≈**55 s**. The **180 s** default is
//    ~3× that worst slow-VM gap, so no healthy compile — a 4:26 cache warm or a 2:18 compile included,
//    both of which print throughout — can trip it.
//
//    **The long silences this arm was blamed for (TC-73) were never compile silences, and raising the
//    number was the wrong remedy — it was proposed, measured, and withdrawn on 2026-09-15.** The
//    stall is a freshly created simulator **CLONE failing to become ready under host load**, not
//    install time and not compile time. Evidence from the CoreSimulator service log
//    (`~/Library/Logs/CoreSimulator/CoreSimulator.log` — see reference/gotchas.md): the killed run's
//    clone booted at 01:04:50 and its per-clone `MobileInstallation/mobile_installation.log.0` is
//    **EMPTY**, i.e. xcodebuild never got as far as installing anything before the kill minutes
//    later. On an idle host the same clone path takes **3 s** end to end — `Boot requested` 13:21:32 →
//    first `Requesting install` 13:21:35 → `Requesting launch of com.example.ExampleApp` 13:21:58 →
//    first xctest spawn 13:22:05. A number sized for the pathological case would have bought a
//    ten-minute hang on every genuinely dead host to cover a clone that should take three seconds.
//
//    **So the remedy is structural: no clone.** ``WorkerCap/runsDirectOnDevice(workers:)`` makes a
//    lane whose resolved worker count is `1` run direct on the destination device, creating no clone
//    at all — and every lane that was ever killed at this boundary (snapshot, accessibility) is
//    serial, on this host and on both CI runners. Those lanes now also STREAM, so their first test
//    line arms the tight testing arm within seconds instead of leaving the whole session under this
//    arm. The parallel lanes that remain (unit, the flat UI pass) boot their clones in seconds and
//    pass on 180 s.
//
//    History: 600 s until 2026-09-08, sized as 2.3× the slowest *whole step* (the 4:26 cache warm),
//    which conflated duration with silence and made a pre-launch hang cost ten minutes when it can
//    cost three. A second 600 s was proposed on 2026-09-15 against the handoff measurements and
//    **withdrawn the same day** once the clone-boot root cause was found; the number has not moved.
//  - **testing** — xcodebuild has left the build phase (see ``leavesBuildPhase(_:)``). Here
//    xcodebuild's OWN per-test allowance caps a single test at `-maximum-test-execution-time-allowance`
//    (300 s), so no test can legitimately be silent past it without xcodebuild timing out first and
//    printing. The 300 s default therefore sits exactly at that ceiling and cannot pre-empt it.
//
//  ONE exception to "silence means the host died", and it is the whole of TC-72: xcodebuild answers a
//  failed runner launch by spawning its own `simctl diagnose --timeout=600` over every booted clone and
//  says nothing at all while it runs. That collection is ACTIVITY — it is the only thing that records
//  why the launch was denied — so a known collector alive under the xcodebuild pid holds the kill off
//  up to ``defaultCollectorTimeout`` (660 s = the collector's own 600 s bound plus grace), past which
//  the collector has overrun its bound and the kill proceeds naming it. See ``CollectorClassifier``.
//
//  > Important: the 2026-09-08 incident went silent *after* `IDERunOperationWorkerFinished`, i.e. with
//  > the build phase over and the launch report already printed — so it is the **testing** threshold
//  > that bounds it, at 5 min rather than the 22:27 it actually cost.
//
//  > Note: this pre-empts xcodebuild's own 600 s "waiting for a response" idle (TC-60) at 300 s —
//  > a *different* 600 s from the watchdog's former build-phase default, and unrelated to it. TC-60
//  > is closed and that shape was a defect (an `-only-testing` list with zero runnable tests), so
//  > surfacing it as a red is the wanted behaviour, not a regression — pass a larger
//  > `--inactivity-timeout` for a lane that genuinely needs to wait longer.
//
//  EVERY threshold is an `armador test` OPTION, never an environment variable. The four variables this
//  plan used to read — `TEST_INACTIVITY_TIMEOUT`, `TEST_INACTIVITY_BUILD_TIMEOUT`,
//  `TEST_INACTIVITY_COLLECTOR_TIMEOUT`, `TEST_WALL_TIMEOUT` — were retired on 2026-09-10 (owner
//  decision: "env vars go always tied to hidden forgettable problems"). A watchdog is precisely the
//  feature a forgotten variable disarms silently, so the effective numbers are now resolved from the
//  command line, listed by `armador test --help`, and printed as `▶ watchdog:` before every run with
//  the flags that moved them named.
//
//  Pure and unit-testable: thresholds, the option resolution, the phase marker set and the rendered
//  summary are all decided here. The timer, the signals and the diagnostics copying are the command
//  layer's — see `TestWatchdog` and `HostDiagnostics` in the `armador` target.
//

import Foundation

/// The inactivity thresholds one `armador test` invocation runs under, resolved from its options.
///
/// A run is bounded by whichever of three limits trips first: silence during the build phase, silence
/// once testing has started, or (opt-in) total wall clock. Each is independently disable-able, and
/// ``isEnabled`` is `false` only when all three are off.
public struct InactivityWatchdogPlan: Sendable, Equatable {
    /// Which half of an `xcodebuild test` invocation the output stream is in.
    ///
    /// The transition is one-way and is decided by ``InactivityWatchdogPlan/leavesBuildPhase(_:)``:
    /// once xcodebuild reports a launch or a test operation, compilation is over for good.
    public enum Phase: String, Sendable, CaseIterable {
        /// xcodebuild is compiling the workspace for testing.
        case building
        /// xcodebuild is launching test hosts and/or running tests.
        case testing
    }

    /// Silence allowed once testing has started — the `--inactivity-timeout` default, in seconds.
    ///
    /// Equal to `-maximum-test-execution-time-allowance`, so xcodebuild's own per-test timeout always
    /// fires first on a genuinely slow test.
    public static let defaultTestingTimeout: TimeInterval = 300

    /// Silence allowed while xcodebuild is still compiling — the `--inactivity-build-timeout`
    /// default, in seconds.
    ///
    /// ~3× the worst healthy gap between two xcodebuild output lines on the slow CI VM (22 s measured,
    /// ≈55 s scaled): this arm bounds *silence*, not step duration.
    ///
    /// The long handoff silences of TC-73 are **not** what this number is for: they were a simulator
    /// clone failing to become ready under host load, and the remedy is
    /// ``WorkerCap/runsDirectOnDevice(workers:)`` — a serial lane creates no clone. Full derivation,
    /// and why a raise to 600 s was proposed and withdrawn on 2026-09-15, in the file header.
    public static let defaultBuildingTimeout: TimeInterval = 180

    /// Silence tolerated while a known collector is running under xcodebuild — the
    /// `--inactivity-collector-timeout` default, in seconds. `0` disables the deferral entirely.
    ///
    /// **660 s = `simctl diagnose`'s own `--timeout=600` plus a minute of grace** (TC-72). xcodebuild
    /// spawns that collector on every booted clone the moment a runner launch fails, and it prints
    /// nothing while it runs; the 300 s testing arm sits below its ceiling, so before this knob existed
    /// the watchdog was *guaranteed* to kill the one collection that names the launch failure's cause.
    /// Past 660 s the collector has overrun its own bound, so the kill proceeds and says so.
    public static let defaultCollectorTimeout: TimeInterval = 660

    /// How long a SIGTERM'd xcodebuild is given to exit before it is SIGKILLed, in seconds.
    public static let terminationGrace: TimeInterval = 15

    /// How often the command layer re-evaluates the verdict, in seconds. Small enough that the
    /// reported silence is accurate to the second, large enough to cost nothing.
    public static let pollInterval: TimeInterval = 5

    /// `armador test`'s exit code when the watchdog killed the run — the next free code after the
    /// 0-test tripwire's `3`, so a lane can tell "the host died" from "tests failed" (`65`),
    /// "the filter matched nothing" (`3`) and "xcodebuild failed to build" without parsing a log.
    public static let exitCode: Int32 = 4

    /// `armador test` option naming the testing-phase threshold. `0` disables the whole watchdog.
    public static let testingTimeoutOption = "--inactivity-timeout"

    /// `armador test` option naming the build-phase threshold. `0` disables that arm only.
    public static let buildingTimeoutOption = "--inactivity-build-timeout"

    /// `armador test` option naming the optional total wall-clock cap. Unpassed or `0` means off.
    public static let wallTimeoutOption = "--wall-timeout"

    /// `armador test` option naming the collector ceiling. `0` disables the deferral, restoring the
    /// pre-TC-72 behaviour where a running `simctl diagnose` cannot save a lane from the kill.
    public static let collectorTimeoutOption = "--inactivity-collector-timeout"

    /// Lower-cased substrings that mean "no longer compiling". Ordered by how early each can appear.
    ///
    /// The last three are the STREAMING lanes' first test line — the ones a run that uses no simulator
    /// clone prints live (native macOS in-process, `--no-parallel`, and since TC-74 any lane whose
    /// worker cap resolves to one). They are what lets such a lane leave the build phase at its first
    /// test rather than sitting under the 180 s build arm for the whole session.
    private static let markers = [
        "idelaunchreport", // xcodebuild is launching a test host
        "iderunoperationworkerfinished", // …and has reported how that went, well or badly
        "failed to launch app with identifier",
        "simulator device failed to launch",
        "idetestoperationsobserverdebug",
        "testing started",
        "running tests...", // xctest's own banner on a direct-on-device run
        "◇ test run started", // Swift Testing's first line when it streams
        "test suite '",
        "test case '"
    ]

    /// Seconds of silence tolerated in ``Phase/building``; `0` means that arm is off.
    public let buildingTimeout: TimeInterval

    /// Seconds of silence tolerated in ``Phase/testing``; `0` means that arm is off.
    public let testingTimeout: TimeInterval

    /// Total seconds the invocation may run, or `nil` when uncapped (the default).
    ///
    /// Off by design: the inactivity arms bound a *hang*, which is the failure that costs CI minutes.
    /// A wall cap additionally bounds a lane that is merely slow, which is a budgeting decision a lane
    /// opts into rather than a default that would turn a slow-but-healthy VM red.
    public let wallTimeout: TimeInterval?

    /// Seconds of silence tolerated while a known collector runs under xcodebuild; `0` means the
    /// watchdog never defers to one.
    public let collectorTimeout: TimeInterval

    /// The option names an invocation passed explicitly, in the order they are declared — so the
    /// `▶ watchdog:` line says not only what the thresholds ARE but which of them a flag moved. Empty
    /// means every arm is on its constant default.
    public let overrides: [String]

    /// Whether anything at all is armed.
    public var isEnabled: Bool {
        buildingTimeout > 0 || testingTimeout > 0 || wallTimeout != nil
    }

    /// Whether a live collector under the xcodebuild pid can hold the kill off at all.
    public var defersToCollector: Bool {
        collectorTimeout > 0
    }

    /// The pre-run line, printed next to the worker cap so one log records both bounds the run has.
    ///
    /// e.g. `build 180 s · testing 300 s · wall off · collector 660 s (defaults)`, or
    /// `disabled (--inactivity-timeout 0)` when the whole watchdog is switched off. When a flag moved
    /// an arm the suffix names it — `… (set by --wall-timeout)` — so a log records whether the numbers
    /// are the constants or this lane's.
    public var summary: String {
        guard isEnabled else {
            return "disabled (\(Self.testingTimeoutOption) 0)"
        }
        let build = buildingTimeout > 0 ? "\(Int(buildingTimeout)) s" : "off"
        let testing = testingTimeout > 0 ? "\(Int(testingTimeout)) s" : "off"
        let wall = wallTimeout.map { "\(Int($0)) s" } ?? "off"
        let collector = collectorTimeout > 0 ? "\(Int(collectorTimeout)) s" : "off"
        let provenance = overrides.isEmpty ? "defaults" : "set by \(overrides.joined(separator: " "))"
        return "build \(build) · testing \(testing) · wall \(wall) · collector \(collector) (\(provenance))"
    }

    /// The explicit form, for tests and for a caller that already has its numbers.
    ///
    /// - Parameters:
    ///   - buildingTimeout: seconds of silence tolerated while compiling; `0` disables that arm.
    ///   - testingTimeout: seconds of silence tolerated once testing started; `0` disables that arm.
    ///   - wallTimeout: total seconds the invocation may run, or `nil` for uncapped.
    ///   - collectorTimeout: seconds of silence tolerated while a collector runs; `0` never defers.
    ///   - overrides: the option names a caller passed explicitly, for the rendered summary.
    public init(buildingTimeout: TimeInterval = InactivityWatchdogPlan.defaultBuildingTimeout,
                testingTimeout: TimeInterval = InactivityWatchdogPlan.defaultTestingTimeout,
                wallTimeout: TimeInterval? = nil,
                collectorTimeout: TimeInterval = InactivityWatchdogPlan.defaultCollectorTimeout,
                overrides: [String] = []) {
        self.buildingTimeout = max(0, buildingTimeout)
        self.testingTimeout = max(0, testingTimeout)
        self.wallTimeout = wallTimeout.flatMap { $0 > 0 ? $0 : nil }
        self.collectorTimeout = max(0, collectorTimeout)
        self.overrides = overrides
    }

    /// Resolve the thresholds from `armador test`'s options — `nil` for any option the invocation did
    /// not pass, which then takes its constant default.
    ///
    /// - `--inactivity-timeout` — testing-phase seconds (default `300`). **`0` disables the whole
    ///   watchdog**, build arm and wall cap included: one option turns the feature off.
    /// - `--inactivity-build-timeout` — build-phase seconds (default `180`); `0` disables that arm
    ///   alone, leaving the testing arm armed.
    /// - `--wall-timeout` — total seconds (default off); `0` or unpassed means uncapped.
    /// - `--inactivity-collector-timeout` — seconds of silence tolerated while a known collector
    ///   runs under xcodebuild (default `660`); `0` never defers to one.
    ///
    /// A negative value falls back to the default rather than silently disarming — a typo must not be
    /// the reason a hang went unbounded. (An unparseable one cannot reach here: ArgumentParser rejects
    /// it before the command runs, which is one thing an option buys over the variables this replaced.)
    public static func resolved(testingTimeout: TimeInterval? = nil,
                                buildingTimeout: TimeInterval? = nil,
                                wallTimeout: TimeInterval? = nil,
                                collectorTimeout: TimeInterval? = nil) -> InactivityWatchdogPlan {
        var overrides: [String] = []
        if testingTimeout != nil {
            overrides.append(testingTimeoutOption)
        }
        if buildingTimeout != nil {
            overrides.append(buildingTimeoutOption)
        }
        if wallTimeout != nil {
            overrides.append(wallTimeoutOption)
        }
        if collectorTimeout != nil {
            overrides.append(collectorTimeoutOption)
        }

        let testing = seconds(testingTimeout, default: defaultTestingTimeout)
        guard testing > 0 else {
            return InactivityWatchdogPlan(buildingTimeout: 0,
                                          testingTimeout: 0,
                                          wallTimeout: nil,
                                          collectorTimeout: 0,
                                          overrides: overrides)
        }
        return InactivityWatchdogPlan(
            buildingTimeout: seconds(buildingTimeout, default: defaultBuildingTimeout),
            testingTimeout: testing,
            wallTimeout: seconds(wallTimeout, default: 0),
            collectorTimeout: seconds(collectorTimeout, default: defaultCollectorTimeout),
            overrides: overrides
        )
    }

    /// Whether this line proves xcodebuild has finished compiling and moved on to launching or running
    /// tests — the one-way switch from ``Phase/building`` to ``Phase/testing``.
    ///
    /// The set is deliberately wider than "a test started". The 2026-09-08 hang printed **zero**
    /// `Test case` lines: the last thing it ever wrote was the launch report for an app host that
    /// never came up. Keying only on `Testing started` would have left that run under the build arm,
    /// whose 180 s is sized for compile silence, not for a host launch or a long-running test; keying
    /// on the launch/test *operation* reports moves it to the 300 s arm, which is the one deliberately
    /// pinned to `-maximum-test-execution-time-allowance` so xcodebuild's own timeout fires first.
    ///
    /// Matching is case-insensitive because xcodebuild is not self-consistent — the same run writes
    /// both `Test suite '…' started` and `Test Suite '…' started`.
    public static func leavesBuildPhase(_ line: String) -> Bool {
        let lowered = line.lowercased()
        return markers.contains { lowered.contains($0) }
    }

    /// An unpassed (`nil`) or negative seconds value falls back to `default`.
    private static func seconds(_ raw: TimeInterval?, default fallback: TimeInterval) -> TimeInterval {
        guard let raw, raw >= 0 else {
            return fallback
        }
        return raw
    }

    /// The threshold for one phase, or `nil` when that arm is disabled.
    public func timeout(for phase: Phase) -> TimeInterval? {
        let value = switch phase {
        case .building:
            buildingTimeout
        case .testing:
            testingTimeout
        }
        return value > 0 ? value : nil
    }
}
