//
//  TestInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The `armador test` invocation (ADR-0022, replacing `run_suite` in mise/lib/test-common.sh): the
//  SINGLE place that assembles `xcodebuild test` arguments. Every suite goes through here — the full
//  workspace run, Logic, Snapshot, Accessibility, UITests, Record — so the worker cap,
//  per-test timeout, destination, and per-suite result bundle are applied STRUCTURALLY; no task can
//  forget the cap because none writes its own `xcodebuild test` line. It also owns the flags of the
//  xcsift post-pass over the saved log (``xcsiftArguments``), mirroring ``BuildInvocation`` so the test
//  path's contract is asserted by a test instead of inlined at the call site. Pure and unit-testable.
//
//  Every number here is a CONSTANT plus an `armador test` option — never an environment variable. The
//  seven `TEST_*` knobs the test path used to read (`TEST_MAX_WORKERS`, `TEST_DEFAULT_ALLOWANCE`,
//  `TEST_MAX_ALLOWANCE`, and the four watchdog thresholds in ``InactivityWatchdogPlan``) were retired
//  on 2026-09-10 for `--max-workers`, `--default-allowance`, `--max-allowance`,
//  `--inactivity-timeout`, `--inactivity-build-timeout`, `--inactivity-collector-timeout` and
//  `--wall-timeout`: an env knob is forgettable configuration that a lane can silently be missing,
//  whereas an option appears in `armador test --help` with its default and is printed before the run.
//

import Foundation
import ReleaseCore

public struct TestInvocation: Sendable {
    /// Seconds above which the xcsift post-pass lists a test in its `slow_tests` table — the default of
    /// `armador test --slow-threshold`.
    ///
    /// **Deliberately a constant plus a command-line option, never an environment variable** (owner
    /// decision, 2026-09-10): a hidden env knob is forgettable configuration, whereas the effective
    /// value is discoverable in `armador test --help` and printed before every run.
    ///
    /// `1.0` is the conventional "a test over a second is worth knowing about" line, not a measurement,
    /// and **how many tests it names is host-dependent** — measured 2026-09-10 on one 8-core/32 GB box,
    /// the iOS unit lane (1194 tests) listed **279** of them, because ~42 `Sample3DKit`
    /// RealityKit tests each report ~12.7 s of a *shared* renderer warm-up charged to every test in a
    /// serialized envelope, and the tail below that is broad (130 over 2 s, 79 over 5 s, 42 over 12 s,
    /// none over 13 s). An earlier saved log of the same lane named only one test at this threshold, so
    /// the count moves with the machine and the cache state — read the table as a per-run cost series,
    /// never as a fixed list of offenders.
    ///
    /// A lane whose work is inherently seconds-long (snapshot renders, UI flows) is therefore expected to
    /// pass a larger `--slow-threshold`, and `--slow-threshold 0` switches the listing off. That this is
    /// an option rather than a hidden variable is what makes raising it per lane discoverable.
    public static let slowTestThresholdSeconds: TimeInterval = 1.0

    /// `-default-test-execution-time-allowance` in seconds — the default of
    /// `armador test --default-allowance`.
    ///
    /// The per-test allowance that turns an infinite hang into a fast, diagnosable per-test failure
    /// (the 2026-07-07 CI outage). Like every other bound on the test path this is a constant plus an
    /// option, never an environment variable: `TEST_DEFAULT_ALLOWANCE` was retired on 2026-09-10.
    public static let defaultAllowanceSeconds: TimeInterval = 120

    /// `-maximum-test-execution-time-allowance` in seconds — the default of
    /// `armador test --max-allowance`, and the ceiling
    /// ``InactivityWatchdogPlan/defaultTestingTimeout`` is deliberately pinned to so xcodebuild's own
    /// per-test timeout always fires before the watchdog does. Retired variable:
    /// `TEST_MAX_ALLOWANCE` (2026-09-10).
    public static let maximumAllowanceSeconds: TimeInterval = 300

    public let scheme: String
    public let destination: String
    public let workspace: URL
    public let resultBundle: URL
    /// Simulator suites run parallel clones (worker-capped); native macOS tests run in-process, so the
    /// parallel-testing flags are omitted there.
    public let parallel: Bool
    public let workers: Int?
    /// Seconds for `-default-test-execution-time-allowance`; `0` omits that flag.
    public let defaultAllowance: TimeInterval
    /// Seconds for `-maximum-test-execution-time-allowance`; `0` omits that flag.
    public let maximumAllowance: TimeInterval
    /// Seconds above which the xcsift post-pass lists a test as slow; `0` omits `--slow-threshold`.
    public let slowThreshold: TimeInterval
    public let extraArguments: [String]

    /// Whether the caller scoped with `-only-testing` — drives the 0-test tripwire (a filter that
    /// matches nothing is a vacuous exit-0 "success" that runs and records nothing).
    public var scopesWithOnlyTesting: Bool {
        extraArguments.contains { $0.hasPrefix("-only-testing") }
    }

    /// Arguments for `xcodebuild` — mirrors the shell `run_suite`: per-test timeouts on every suite
    /// (an infinite hang becomes a fast, diagnosable per-test failure — the 2026-07-07 CI outage),
    /// the result bundle per label, and the worker cap when parallel.
    ///
    /// **Every invocation, every platform, every lane also carries `-collect-test-diagnostics never`.**
    /// xcodebuild's default is `on-failure`: after a failed test ATTEMPT it goes and collects verbose
    /// diagnostics (a sysdiagnose-class bundle) from the device or simulator. Measured 2026-09-15 on
    /// Xcode 27.0 with the iOS/visionOS 27.0 runtimes, that collection does not complete — it stalls for
    /// its own 600 s and then logs `IDETestOperationsObserverDebug: Failure collecting diagnostics from
    /// simulator: Timed out after 600.0 seconds while waiting for a response from the invoked process`.
    /// It fires per failed attempt, retries included, so `test-uitests` paid it twice in one dress
    /// rehearsal (pass 1a: 799 s elapsed for a three-minute suite; pass 2: 774 s) and both visionOS UI
    /// lanes paid it once each (15 tests in 317 s, then 600 s of waiting, for a 967 s wall; 14 tests in
    /// 186 s, then the same wait) — about 40 minutes of a ~75-minute run spent waiting for a bundle that
    /// never arrives.
    ///
    /// Nothing diagnostic is lost. armador already collects its own host diagnostics on a red
    /// (`build/host-diagnostics-<label>/`), and the `.xcresult` attachments a red test leaves behind —
    /// screenshots, the UI hierarchy, per-activity logs — are written by the test runner, not by this
    /// switch: per the flag's description it governs "whether or not testing collects verbose
    /// diagnostics (like a sysdiagnose) when encountering a failure", which is the extra device-side
    /// capture, not the result bundle.
    public var xcodebuildArguments: [String] {
        var arguments = [
            "test",
            "-workspace", workspace.path,
            "-scheme", scheme,
            "-destination", destination
        ]
        if parallel {
            arguments += ["-parallel-testing-enabled", "YES"]
            if let workers {
                arguments += ["-maximum-parallel-testing-workers", String(workers)]
            }
        }
        // `0` on BOTH allowances is the one way to hand the per-test timeout back to xcodebuild
        // entirely; `0` on one of them omits just that flag.
        arguments += ["-test-timeouts-enabled", defaultAllowance > 0 || maximumAllowance > 0 ? "YES" : "NO"]
        if defaultAllowance > 0 {
            arguments += ["-default-test-execution-time-allowance", Self.allowanceText(defaultAllowance)]
        }
        if maximumAllowance > 0 {
            arguments += ["-maximum-test-execution-time-allowance", Self.allowanceText(maximumAllowance)]
        }
        arguments += ["-collect-test-diagnostics", "never"]
        arguments += ["-resultBundlePath", resultBundle.path]
        return arguments + extraArguments
    }

    /// Arguments for the xcsift post-pass over the saved raw log — the test path's mirror of
    /// ``BuildInvocation/xcsiftArguments``, kept here so it is pure and unit-testable.
    ///
    /// Deliberately **not** the build path's flag set:
    /// - No `-q`: a test lane's summary is wanted on every run, green included.
    /// - No `-W`: warnings-as-errors belongs to the build gate. A test run recompiles, so gating it on a
    ///   warning would turn a suite red for a lint-shaped reason.
    /// - No `-E`: a red suite is already caught from **xcodebuild's own** exit code, which `TestCommand`
    ///   checks before it looks at xcsift at all. Adding `-E` would make a parsed summary a second,
    ///   independent verdict, so a future parser change could move a lane's colour — see `TestCommand`.
    /// - No `-c`: measured on this repo, coverage never appeared and the flag cost ~14 s per suite.
    ///   xcsift's coverage reader auto-detects a SwiftPM `.build/` layout, which an xcodebuild run does
    ///   not have; pointing `--coverage-path` at the DerivedData `ProfileData` directory or at the
    ///   `.xcresult` produced nothing either. The xcodebuild-side instrument is
    ///   `xcrun xccov view --report --json <bundle>.xcresult`, which xcsift does not touch.
    /// - No `--xcbeautify` (TC-82), unlike the build path: armador tees **raw** xcodebuild output,
    ///   while `tuist xcodebuild build` is formatted by Tuist's xcbeautify. In that mode xcsift 1.5.0
    ///   claims every line starting `✔ ` as an xcbeautify pass — Swift Testing's own
    ///   `✔ Test "…" passed after …` included — so the pass never clears its last-started-test slot:
    ///   on any log with `** TEST FAILED **` the last Swift Testing test to start is reported as
    ///   "Test did not complete", and `passed_tests` over-counts on green runs too. Without the flag the
    ///   counts match the `.xcresult`. ``xcsiftSummaryArguments`` omits it for the same reason.
    public var xcsiftArguments: [String] {
        var arguments = ["-w", "-f", "toon"]
        if slowThreshold > 0 {
            arguments += ["--slow-threshold", Self.secondsText(slowThreshold)]
        }
        return arguments
    }

    /// The near-allowance warning for this run's default per-test allowance (testing plan item 3).
    public var nearAllowanceCheck: NearAllowanceCheck {
        NearAllowanceCheck(defaultAllowance: defaultAllowance)
    }

    /// Arguments for the SECOND, internal xcsift pass over the saved raw log: the `-f json` document
    /// the run summary and the near-allowance warning read (TC-75). The TOON pass above is untouched.
    ///
    /// Its `--slow-threshold` is its own and changes nothing the user sees: xcsift's only per-test
    /// durations are `slow_tests`, so this pass asks for every test above the LOWER of the user's
    /// `--slow-threshold` and the near-allowance threshold, and the summary filters each list back to
    /// its own threshold. When both are off it carries none and the document has no `slow_tests`.
    ///
    /// No `--xcbeautify`, as in ``xcsiftArguments``: the input is raw xcodebuild output, and the flag
    /// makes xcsift invent a "did not complete" failure the run summary's Failed-tests table would list.
    public var xcsiftSummaryArguments: [String] {
        let arguments = ["-f", "json"]
        let thresholds = [slowThreshold, nearAllowanceCheck.threshold ?? 0].filter { $0 > 0 }
        guard let lowest = thresholds.min() else {
            return arguments
        }
        return arguments + ["--slow-threshold", Self.secondsText(lowest)]
    }

    /// The pre-run line, printed beside the worker cap and the watchdog so one log records every bound
    /// and every signal the run was asked for.
    ///
    /// e.g. `listing tests slower than 1.0 s`, or `off (--slow-threshold 0)`.
    public var slowThresholdSummary: String {
        guard slowThreshold > 0 else {
            return "off (--slow-threshold 0)"
        }
        return "listing tests slower than \(Self.secondsText(slowThreshold)) s"
    }

    /// The pre-run line for the per-test allowances, printed beside the worker cap and the watchdog so
    /// one log carries every bound the run has — including the two that are not the watchdog's and are
    /// the ones that bite while a test is actually EXECUTING.
    ///
    /// e.g. `default 120 s · max 300 s`, or `off (--default-allowance 0 --max-allowance 0)`.
    public var allowanceSummary: String {
        guard defaultAllowance > 0 || maximumAllowance > 0 else {
            return "off (--default-allowance 0 --max-allowance 0)"
        }
        let base = defaultAllowance > 0 ? "default \(Self.allowanceText(defaultAllowance)) s" : "default off"
        let maximum = maximumAllowance > 0 ? "max \(Self.allowanceText(maximumAllowance)) s" : "max off"
        return "\(base) · \(maximum)"
    }

    public init(scheme: String,
                destination: String,
                workspace: URL,
                resultBundle: URL,
                parallel: Bool,
                workers: Int?,
                defaultAllowance: TimeInterval = TestInvocation.defaultAllowanceSeconds,
                maximumAllowance: TimeInterval = TestInvocation.maximumAllowanceSeconds,
                slowThreshold: TimeInterval = TestInvocation.slowTestThresholdSeconds,
                extraArguments: [String] = []) {
        self.scheme = scheme
        self.destination = destination
        self.workspace = workspace
        self.resultBundle = resultBundle
        self.parallel = parallel
        self.workers = workers
        self.defaultAllowance = max(0, defaultAllowance)
        self.maximumAllowance = max(0, maximumAllowance)
        self.slowThreshold = max(0, slowThreshold)
        self.extraArguments = extraArguments
    }

    /// A seconds value rendered for a flag and for the banner: `1.0`, `2.5`, `0.25`.
    private static func secondsText(_ seconds: TimeInterval) -> String {
        String(seconds)
    }

    /// A per-test allowance rendered for xcodebuild, which wants whole seconds: `120`, not `120.0`.
    /// A fractional value is rounded up — an allowance is a ceiling, so rounding it down would make
    /// the effective bound tighter than the one the caller asked for.
    private static func allowanceText(_ seconds: TimeInterval) -> String {
        String(Int(seconds.rounded(.up)))
    }

    /// Default scheme per platform: iOS/visionOS run the full workspace; native macOS defaults to the
    /// historically macOS-test-adopted module. (Since ADR-0019 the snapshot stack IS macOS-capable —
    /// run it explicitly by naming the test scheme and its snapshot plan, as `test-snapshot --macos` does.)
    public static func defaultScheme(for platform: Platform) -> String {
        switch platform {
        case .iOS,
             .visionOS:
            "ExampleApp-Workspace"
        case .macOS:
            "Sample3DKit"
        }
    }

    /// `build/TestResults.xcresult` for the full run (empty label), else `build/TestResults-<label>.xcresult`.
    public static func resultBundleURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "TestResults.xcresult" : "TestResults-\(label).xcresult")
    }

    /// The raw xcodebuild log tee'd beside the bundle — a killed hang leaves a partial log on disk
    /// showing exactly where it stalled; xcsift post-processes this same file for the summary.
    public static func rawLogURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "xcodebuild.log" : "xcodebuild-\(label).log")
    }

    /// The run's Markdown summary (TC-75), named like its two siblings: `build/TestSummary-<label>.md`,
    /// or `build/TestSummary.md` for the unlabelled run. Written on every run, red and killed included.
    public static func summaryURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "TestSummary.md" : "TestSummary-\(label).md")
    }
}
