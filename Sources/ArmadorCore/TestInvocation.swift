//
//  TestInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// The `armador test` invocation: the one place that assembles `xcodebuild test` arguments (ADR-0003).
///
/// Every suite goes through it, so the worker cap, the per-test timeouts, the destination and the
/// per-suite result bundle cannot be forgotten by a task. It also owns the flags of the xcsift
/// post-pass over the saved log. A run that forwards `-testPlan` takes its tuning from the plan unless
/// the caller typed the option (``TestTuningOptions``). Every bound is a constant plus an option, never
/// an environment variable (`specs/testing-strategy.md` § *Tuning flags, not environment variables*).
public struct TestInvocation: Sendable {
    /// Seconds above which the xcsift post-pass lists a test in its `slow_tests` table — the default of
    /// `armador test --slow-threshold`.
    ///
    /// `1.0` is a convention, not a measurement, and how many tests it names depends on the host and the
    /// cache state, so the table is a per-run cost series, not a fixed list. A lane of inherently slow
    /// tests passes a larger threshold; `0` switches the listing off.
    public static let slowTestThresholdSeconds: TimeInterval = 1.0

    /// `-default-test-execution-time-allowance` in seconds — the default of
    /// `armador test --default-allowance`. It turns a hang into a fast, diagnosable per-test failure.
    public static let defaultAllowanceSeconds: TimeInterval = 120

    /// `-maximum-test-execution-time-allowance` in seconds — the default of
    /// `armador test --max-allowance`.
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
    /// Seconds for `-default-test-execution-time-allowance`; `0` omits that flag. The caller's value,
    /// else ``defaultAllowanceSeconds`` — which every plan also carries, so the near-allowance warning
    /// reads the same number either way.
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

    /// Whether the run is scoped with `-only-testing`, typed or added by ``PlanTargetSelection``, which
    /// arms the 0-test tripwire: a filter that matches nothing exits 0 having run nothing. A
    /// build-for-testing run executes no test, so it is never armed there.
    public var scopesWithOnlyTesting: Bool {
        mode.runsTests && extraArguments.contains { $0.hasPrefix("-only-testing") }
    }

    /// Whether the forwarded `-testPlan` owns the run's tuning — parallelism, the per-test allowances
    /// and diagnostics collection. A lane is a plan (ADR-0004), so its tuning lives in the plan file,
    /// where Xcode and the command line read the same values (ADR-0006).
    public var planOwnsTuning: Bool {
        testPlan != nil
    }

    /// Arguments for `xcodebuild`: the destination, the result bundle per label, and the tuning flags.
    ///
    /// With `-testPlan`, armador writes no tuning flag the caller did not type: the plan carries it
    /// (`specs/testing-strategy.md` § *The plans carry the lane's tuning*), and a typed option wins
    /// because an xcodebuild flag overrides the plan. Without a plan, armador's defaults apply — the
    /// per-test timeouts, the worker cap when parallel, and `-collect-test-diagnostics never`.
    ///
    /// Build-for-testing writes no tuning flag, since it executes no test. Test-without-building names
    /// neither `-workspace` nor `-scheme`, which `-testProductsPath` excludes.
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
    /// Without a plan a serial run omits both flags, so it runs on the device with no clone.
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
    /// ``BuildInvocation/xcsiftArguments``, deliberately not the build path's flag set:
    /// - No `-q`: a test lane's summary is wanted on every run, green included.
    /// - `-W -E` under build-for-testing only: that run compiles every test target and executes no
    ///   test, so its log is build output alone and a warning in it fails the run — the one log-level
    ///   net for the warnings `SWIFT_TREAT_WARNINGS_AS_ERRORS` cannot promote, such as a main-actor
    ///   isolation warning on an Objective-C SDK declaration, which Swift 6 imports as `@preconcurrency`
    ///   (`specs/build-and-commands.md` § Configuration). A running mode carries neither: its log also
    ///   holds test-time output, and its verdict is xcodebuild's exit code alone, so no parser change
    ///   can move a suite's colour.
    /// - No `-c`: xcsift's coverage reader is SwiftPM-only (`reference/gotchas.md` § *xcsift's `-c`
    ///   produced NO coverage from an xcodebuild log…*).
    /// - No `--xcbeautify`: the log is raw xcodebuild output, and on raw input the flag invents a "Test
    ///   did not complete" failure (`reference/gotchas.md` § *xcsift's `--xcbeautify` on RAW xcodebuild
    ///   output…*).
    public var xcsiftArguments: [String] {
        var arguments = ["-w"]
        if !mode.runsTests {
            arguments += ["-W", "-E"]
        }
        arguments += ["-f", "toon"]
        if slowThreshold > 0 {
            arguments += ["--slow-threshold", Self.secondsText(slowThreshold)]
        }
        return arguments
    }

    /// The near-allowance warning for this run's default per-test allowance.
    public var nearAllowanceCheck: NearAllowanceCheck {
        NearAllowanceCheck(defaultAllowance: defaultAllowance)
    }

    /// Arguments for the SECOND, internal xcsift pass over the saved raw log: the `-f json` document
    /// the run summary and the near-allowance warning read.
    ///
    /// xcsift's only per-test durations are `slow_tests`, so this pass asks for every test above the
    /// lower of the user's `--slow-threshold` and the near-allowance threshold, and the summary filters
    /// each list back to its own threshold. No `--xcbeautify`, as in ``xcsiftArguments``.
    ///
    /// `-W` under build-for-testing only, as in ``xcsiftArguments``: without it xcsift counts a warning
    /// but lists no entry, so the warning that failed the run would be missing from `errors[]`, which
    /// the record, the run summary and the PR comment list. No `-E`: this pass's exit code is not read.
    public var xcsiftSummaryArguments: [String] {
        let arguments = mode.runsTests ? ["-f", "json"] : ["-W", "-f", "json"]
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
    /// every bound armador applies. A run that hangs outside a test is bounded by the CI job's
    /// timeout, not by armador.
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

    /// Default scheme: the full workspace on every platform; a run that needs another (one module where
    /// the whole workspace does not build for the Mac, say) passes it by name. Its other lanes name the
    /// test scheme and a plan, as `test-snapshot --macos` does.
    public static func defaultScheme(for _: Platform) -> String {
        AppIdentity.workspaceScheme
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

    /// The run's Markdown summary, named like its two siblings: `build/TestSummary-<label>.md`,
    /// or `build/TestSummary.md` for the unlabelled run. Written on every run, red and killed included.
    public static func summaryURL(label: String, buildDir: URL) -> URL {
        buildDir.appendingPathComponent(label.isEmpty ? "TestSummary.md" : "TestSummary-\(label).md")
    }

    /// The line filter both xcsift passes read the saved log through: ``XcodebuildOutputBoundary`` in its
    /// test-run form and, under build-for-testing only, ``AssetCatalogTraitSetFilter`` over it, because
    /// that mode's `-W` would fail the run on the one warning armador lets through. In a running mode the
    /// line stays a warning xcsift counts.
    ///
    /// - Parameter letThrough: Where the lines held back are recorded; the silent pass leaves it out, so
    ///   the printed pass alone says them.
    public func xcsiftLineFilter(recordingIn letThrough: LetThroughWarnings? = nil) -> any ShellLineFilter {
        let boundary = XcodebuildOutputBoundary(afterMarker: .testResults)
        guard !mode.runsTests else {
            return boundary
        }
        return AssetCatalogTraitSetFilter(boundary: boundary, recordingIn: letThrough)
    }
}
