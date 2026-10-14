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
//  Since 2026-09-30 a run that forwards `-testPlan <Plan>` takes its tuning — parallelism, the per-test
//  allowances, diagnostics collection — from the plan file, and armador writes those flags only when
//  the caller typed the matching option (``TestTuningOptions``). A run without a plan keeps the
//  defaults below.
//
//  Every number here is a CONSTANT plus an `armador test` option — never an environment variable. The
//  `TEST_*` knobs the test path used to read (`TEST_MAX_WORKERS`, `TEST_DEFAULT_ALLOWANCE`,
//  `TEST_MAX_ALLOWANCE`) were retired on 2026-09-10 for `--max-workers`, `--default-allowance` and
//  `--max-allowance`: an env knob is forgettable configuration that a lane can silently be missing,
//  whereas an option appears in `armador test --help` with its default and is printed before the run.
//  (The four watchdog knobs retired the same day went further on 2026-09-26: the inactivity watchdog
//  itself was removed, and a run that never exits is bounded by the CI service's own timeout.)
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
    /// `armador test --max-allowance`. Retired variable: `TEST_MAX_ALLOWANCE` (2026-09-10).
    public static let maximumAllowanceSeconds: TimeInterval = 300

    public let scheme: String
    public let destination: String
    public let workspace: URL
    public let resultBundle: URL
    /// Whether the run asks xcodebuild for parallel clones. Native macOS tests run in-process, so the
    /// parallel-testing flags are omitted there; with `-testPlan` and no ``TestTuningOptions/parallelism``
    /// in ``explicitOptions`` this is false and the plan decides.
    public let parallel: Bool
    public let workers: Int?
    /// Seconds for `-default-test-execution-time-allowance`; `0` omits that flag. The effective value —
    /// the caller's, else ``defaultAllowanceSeconds``, which is also what every plan carries
    /// (`TestPlanTuningTests`), so the near-allowance warning reads the same number either way.
    public let defaultAllowance: TimeInterval
    /// Seconds for `-maximum-test-execution-time-allowance`; `0` omits that flag.
    public let maximumAllowance: TimeInterval
    /// Seconds above which the xcsift post-pass lists a test as slow; `0` omits `--slow-threshold`.
    public let slowThreshold: TimeInterval
    public let extraArguments: [String]
    /// The tuning options the caller typed. Read only when the run forwards `-testPlan`: a typed
    /// option overrides the plan's setting, an untyped one leaves it to the plan.
    public let explicitOptions: TestTuningOptions
    /// Build and test in one action (every lane), or one half of the split across two machines.
    public let mode: TestBuildMode

    /// Whether the caller scoped with `-only-testing` — drives the 0-test tripwire (a filter that
    /// matches nothing is a vacuous exit-0 "success" that runs and records nothing). A build-for-testing
    /// run executes no test, so the tripwire never applies to it.
    public var scopesWithOnlyTesting: Bool {
        mode.runsTests && extraArguments.contains { $0.hasPrefix("-only-testing") }
    }

    /// Whether the forwarded `-testPlan` owns the run's tuning — parallelism, the per-test allowances
    /// and diagnostics collection (owner decision, 2026-09-30). A lane is a plan (ADR-0028), and its
    /// tuning is written in the plan file, where Xcode and the command line read the same values.
    public var planOwnsTuning: Bool {
        testPlan != nil
    }

    /// Arguments for `xcodebuild`: the destination, the result bundle per label, and the tuning flags.
    ///
    /// **With `-testPlan`, armador writes no tuning flag the caller did not type.** The plan carries
    /// "Execute in parallel" per target, the test timeouts and their two allowances, and "collect
    /// diagnostics: never" (`specs/testing-strategy.md` § *The plans carry the lane's tuning*, which also
    /// holds why diagnostics collection is off). A typed `--max-workers` / `--no-parallel` /
    /// `--default-allowance` / `--max-allowance` still wins over the plan, because an xcodebuild flag
    /// overrides the plan's setting.
    ///
    /// **Without `-testPlan`** — a module scheme, the full workspace — armador's own defaults apply as
    /// they always have: per-test timeouts on every suite (an infinite hang becomes a fast, diagnosable
    /// per-test failure — the 2026-07-07 CI outage), the worker cap when parallel, and
    /// `-collect-test-diagnostics never` (the same reason as the plans').
    ///
    /// **The split modes** (``TestBuildMode``): build-for-testing writes the workspace, scheme and
    /// destination plus `-testProductsPath`, the result bundle and the forwarded arguments (the plan
    /// selects what is built) — and no tuning flag, since it executes no test. Test-without-building
    /// names neither `-workspace` nor `-scheme` (`-testProductsPath` excludes both; the bundle carries
    /// them) and otherwise writes exactly what a build-and-test run writes.
    public var xcodebuildArguments: [String] {
        var arguments = [mode.action]
        switch mode {
        case .buildAndTest:
            arguments += ["-workspace", workspace.path, "-scheme", scheme, "-destination", destination]
        case let .buildForTesting(products):
            arguments += [
                "-workspace",
                workspace.path,
                "-scheme",
                scheme,
                "-destination",
                destination,
                "-testProductsPath",
                products.path,
                "-resultBundlePath",
                resultBundle.path
            ]
            return arguments + extraArguments
        case let .testWithoutBuilding(products):
            arguments += ["-testProductsPath", products.path, "-destination", destination]
        }
        arguments += parallelArguments
        arguments += allowanceArguments
        if !planOwnsTuning {
            arguments += ["-collect-test-diagnostics", "never"]
        }
        arguments += ["-resultBundlePath", resultBundle.path]
        return arguments + extraArguments
    }

    /// The parallel-testing flags. With a plan and no typed parallelism: none, the plan decides. With
    /// a plan and a typed serial request (`--no-parallel`, or `--max-workers` resolving to one):
    /// `-parallel-testing-enabled NO`, because an omitted flag would hand the choice back to the plan.
    /// Without a plan a serial run omits both flags, as it always has (TC-74).
    private var parallelArguments: [String] {
        if planOwnsTuning {
            guard explicitOptions.contains(.parallelism) else {
                return []
            }
            guard parallel else {
                return ["-parallel-testing-enabled", "NO"]
            }
        }
        guard parallel else {
            return []
        }
        var arguments = ["-parallel-testing-enabled", "YES"]
        if let workers {
            arguments += ["-maximum-parallel-testing-workers", String(workers)]
        }
        return arguments
    }

    /// The per-test timeout flags. Each allowance is written only when it is armador's to write —
    /// always without a plan, only when typed with one. `0` on BOTH allowances is the one way to hand
    /// the per-test timeout back to xcodebuild entirely; `0` on one of them omits just that flag, and
    /// with a plan an untyped allowance stays the plan's, so the timeouts stay enabled.
    private var allowanceArguments: [String] {
        let writesDefault = !planOwnsTuning || explicitOptions.contains(.defaultAllowance)
        let writesMaximum = !planOwnsTuning || explicitOptions.contains(.maximumAllowance)
        guard writesDefault || writesMaximum else {
            return []
        }
        let armed = (!writesDefault || defaultAllowance > 0) || (!writesMaximum || maximumAllowance > 0)
        var arguments = ["-test-timeouts-enabled", armed ? "YES" : "NO"]
        if writesDefault, defaultAllowance > 0 {
            arguments += ["-default-test-execution-time-allowance", Self.allowanceText(defaultAllowance)]
        }
        if writesMaximum, maximumAllowance > 0 {
            arguments += ["-maximum-test-execution-time-allowance", Self.allowanceText(maximumAllowance)]
        }
        return arguments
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
    /// - No `--xcbeautify` (TC-82), as on the build path: armador tees **raw** xcodebuild output on both
    ///   routes (`--verbose` keeps `tuist xcodebuild` from formatting it through Tuist's xcbeautify), and
    ///   the flag is right only for formatted input. In that mode xcsift 1.5.0,
    ///   re-checked on 1.6.0, claims every line starting `✔ ` as an xcbeautify pass — Swift Testing's
    ///   own `✔ Test "…" passed after …` included — so the pass never clears its last-started-test slot:
    ///   on any log with `** TEST FAILED **` the last Swift Testing test to start is reported as
    ///   "Test did not complete", and `passed_tests` over-counts on green runs too. Without the flag the
    ///   counts match the `.xcresult` on the serial lanes; on the parallel-worker unit lanes xcsift's
    ///   `passed_tests` reads a few below the bundle's total on both versions, which is why the run
    ///   summary's counts come from the bundle. ``xcsiftSummaryArguments`` omits it for the same reason.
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

    /// The pre-run line, printed beside the worker cap and the allowances so one log records every bound
    /// and every signal the run was asked for.
    ///
    /// e.g. `listing tests slower than 1.0 s`, or `off (--slow-threshold 0)`.
    public var slowThresholdSummary: String {
        guard slowThreshold > 0 else {
            return "off (--slow-threshold 0)"
        }
        return "listing tests slower than \(Self.secondsText(slowThreshold)) s"
    }

    /// The pre-run line for the per-test allowances, printed beside the worker cap so one log carries
    /// every bound armador applies — the two that bite while a test is actually EXECUTING. A run that
    /// never gets that far is bounded by the CI service's own timeout, not by armador.
    ///
    /// e.g. `default 120 s · max 300 s`, `off (--default-allowance 0 --max-allowance 0)`, or — with
    /// `-testPlan` and neither option typed — `from the test plan (UITests)`.
    public var allowanceSummary: String {
        let planDefault = planOwnsTuning && !explicitOptions.contains(.defaultAllowance)
        let planMaximum = planOwnsTuning && !explicitOptions.contains(.maximumAllowance)
        if planDefault, planMaximum {
            return "from the test plan (\(testPlan ?? ""))"
        }
        guard planDefault || planMaximum || defaultAllowance > 0 || maximumAllowance > 0 else {
            return "off (--default-allowance 0 --max-allowance 0)"
        }
        let base = if planDefault {
            "default from the test plan"
        } else {
            defaultAllowance > 0 ? "default \(Self.allowanceText(defaultAllowance)) s" : "default off"
        }
        let maximum = if planMaximum {
            "max from the test plan"
        } else {
            maximumAllowance > 0 ? "max \(Self.allowanceText(maximumAllowance)) s" : "max off"
        }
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
                extraArguments: [String] = [],
                explicitOptions: TestTuningOptions = [],
                mode: TestBuildMode = .buildAndTest) {
        self.mode = mode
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
        self.explicitOptions = explicitOptions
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
