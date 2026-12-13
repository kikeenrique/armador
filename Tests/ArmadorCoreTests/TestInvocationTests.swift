//
//  TestInvocationTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestInvocation")
struct TestInvocationTests {
    private func makeInvocation(parallel: Bool = true,
                                workers: Int? = 3,
                                defaultAllowance: TimeInterval = TestInvocation.defaultAllowanceSeconds,
                                maximumAllowance: TimeInterval = TestInvocation.maximumAllowanceSeconds,
                                slowThreshold: TimeInterval = TestInvocation.slowTestThresholdSeconds,
                                extraArguments: [String] = []) -> TestInvocation {
        TestInvocation(
            scheme: "ExampleApp-Tests",
            destination: "platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
            resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-Unit.xcresult"),
            parallel: parallel,
            workers: workers,
            defaultAllowance: defaultAllowance,
            maximumAllowance: maximumAllowance,
            slowThreshold: slowThreshold,
            extraArguments: extraArguments
        )
    }

    @Test("parallel simulator run carries the worker cap and timeouts")
    func parallelArguments() {
        // Given/When: the arguments of a parallel simulator run capped at 3 workers.
        let arguments = makeInvocation().xcodebuildArguments
        // Then: the whole argv, in order.
        #expect(arguments == [
            "test",
            "-workspace", "/repo/ExampleApp.xcworkspace",
            "-scheme", "ExampleApp-Tests",
            "-destination", "platform=iOS Simulator,name=iPhone 17 Pro,OS=26.5",
            "-parallel-testing-enabled", "YES",
            "-maximum-parallel-testing-workers", "3",
            "-test-timeouts-enabled", "YES",
            "-default-test-execution-time-allowance", "120",
            "-maximum-test-execution-time-allowance", "300",
            "-collect-test-diagnostics", "never",
            "-resultBundlePath", "/repo/build/TestResults-Unit.xcresult"
        ])
    }

    @Test("a simulator run disables xcodebuild's own per-failure diagnostics collection")
    func simulatorDisablesDiagnosticsCollection() throws {
        // Given/When: the ordinary parallel simulator lane.
        let arguments = makeInvocation().xcodebuildArguments

        // Then: the flag is present with `never`, so a failed attempt never waits out the sysdiagnose
        // collection the `on-failure` default can stall in.
        let index = try #require(arguments.firstIndex(of: "-collect-test-diagnostics"))
        #expect(arguments[index + 1] == "never")
    }

    @Test("a macOS in-process run disables the diagnostics collection too")
    func macOSDisablesDiagnosticsCollection() throws {
        // Given/When: the native macOS shape — no parallel clones.
        let arguments = makeInvocation(parallel: false, workers: nil).xcodebuildArguments

        // Then: the flag pair rides every platform, not just the simulator lanes.
        let index = try #require(arguments.firstIndex(of: "-collect-test-diagnostics"))
        #expect(arguments[index + 1] == "never")
    }

    @Test("nil workers lets xcodebuild auto-size (no cap flag)")
    func autoSizedWorkers() {
        // Given/When: a parallel run with no worker count.
        let arguments = makeInvocation(workers: nil).xcodebuildArguments
        // Then: parallel testing on, no cap.
        #expect(arguments.contains("-parallel-testing-enabled"))
        #expect(!arguments.contains("-maximum-parallel-testing-workers"))
    }

    @Test("macOS in-process run omits the parallel flags but keeps timeouts")
    func macOSArguments() {
        // Given/When: the native macOS shape — not parallel, no workers.
        let arguments = makeInvocation(parallel: false, workers: nil).xcodebuildArguments
        // Then: no parallel flag, timeouts still on.
        #expect(!arguments.contains("-parallel-testing-enabled"))
        #expect(arguments.contains("-test-timeouts-enabled"))
    }

    // MARK: - A cap of one worker is invoked as a direct-on-device run

    /// The composition `TestCommand` performs between ``WorkerCap`` and this type: a simulator lane
    /// asks for parallel testing, the cap resolves, and a cap of exactly `1` turns the request off.
    private func makeSimulatorInvocation(override: Int?, performanceCores: Int, memoryGB: Int) -> TestInvocation {
        let resolved = WorkerCap.resolution(override: override,
                                            performanceCores: performanceCores,
                                            memoryBytes: Int64(memoryGB) * 1_073_741_824)
        let direct = WorkerCap.runsDirectOnDevice(workers: resolved.workers)
        return makeInvocation(parallel: !direct, workers: direct ? nil : resolved.workers)
    }

    @Test("a resolved cap of 1 omits BOTH parallel flags — the lane runs direct on the device")
    func oneWorkerOmitsTheParallelFlags() {
        // Given/When: `--max-workers=1` on a roomy host.
        let arguments = makeSimulatorInvocation(override: 1, performanceCores: 12, memoryGB: 36)
            .xcodebuildArguments

        // Then: no clone is requested, so the suite streams its test lines instead of buffering the
        // whole session to the end, and the tests still run serially. The per-test bounds are untouched.
        #expect(!arguments.contains("-parallel-testing-enabled"))
        #expect(!arguments.contains("-maximum-parallel-testing-workers"))
        #expect(arguments.contains("-test-timeouts-enabled"))
        #expect(arguments.contains("-resultBundlePath"))
    }

    @Test("a resolved cap of 2 keeps the parallel flags — clones are what it asked for")
    func twoWorkersKeepTheParallelFlags() throws {
        // Given/When: the smallest genuinely parallel cap (an 8 GB host's memory bound).
        let arguments = makeSimulatorInvocation(override: nil, performanceCores: 4, memoryGB: 8)
            .xcodebuildArguments

        // Then: both flags, carrying the resolved count.
        let index = try #require(arguments.firstIndex(of: "-maximum-parallel-testing-workers"))
        #expect(arguments[index + 1] == "2")
        #expect(arguments.contains("-parallel-testing-enabled"))
    }

    @Test("--max-workers=0 still asks for parallel testing and lets xcodebuild auto-size")
    func autoSizingOverrideStaysParallel() {
        // Given/When: `0` means "no cap flag", NOT "one worker" — it must not be re-read as serial.
        let arguments = makeSimulatorInvocation(override: 0, performanceCores: 12, memoryGB: 36)
            .xcodebuildArguments

        // Then: the parallel switch stays on with no explicit count.
        #expect(arguments.contains("-parallel-testing-enabled"))
        #expect(!arguments.contains("-maximum-parallel-testing-workers"))
    }

    @Test("a 1-perf-core box resolves to one worker on its own and also runs direct")
    func tinyBoxRunsDirectWithoutAnOverride() {
        // Given/When: no `--max-workers` at all, on a box whose CPU bound is 1 — the rule is about the
        // RESOLVED count, so it fires without anyone typing a flag.
        let arguments = makeSimulatorInvocation(override: nil, performanceCores: 1, memoryGB: 4)
            .xcodebuildArguments

        // Then: direct on the device, same as an explicit `--max-workers=1`.
        #expect(!arguments.contains("-parallel-testing-enabled"))
    }

    @Test("extra xcodebuild arguments append at the end")
    func extraArguments() {
        // Given/When: an invocation with three forwarded arguments.
        let arguments = makeInvocation(extraArguments: ["-retry-tests-on-failure", "-test-iterations", "3"])
            .xcodebuildArguments
        // Then: they close the argv, in order.
        #expect(arguments.suffix(3) == ["-retry-tests-on-failure", "-test-iterations", "3"])
    }

    @Test("-only-testing in the extras trips the tripwire flag")
    func onlyTestingDetection() {
        // Given/When/Then: an `-only-testing:` selector scopes the run; a `-skip-testing:` one does not.
        #expect(makeInvocation(extraArguments: ["-only-testing:Target/Suite"]).scopesWithOnlyTesting)
        #expect(!makeInvocation(extraArguments: ["-skip-testing:Target"]).scopesWithOnlyTesting)
    }

    @Test("xcsift post-pass flags: the default set lists slow tests at the default threshold")
    func xcsiftArgumentsDefault() {
        // Given/When/Then: the default invocation's TOON pass lists tests slower than 1 s.
        #expect(makeInvocation().xcsiftArguments == [
            "-w", "-f", "toon", "--slow-threshold", "1.0"
        ])
    }

    @Test("xcsift post-pass flags: an explicit --slow-threshold carries its own seconds through")
    func xcsiftArgumentsCustomThreshold() {
        // Given/When: the TOON pass of a run with `--slow-threshold 2.5`.
        let arguments = makeInvocation(slowThreshold: 2.5).xcsiftArguments
        // Then: the pass carries 2.5.
        #expect(arguments.suffix(2) == ["--slow-threshold", "2.5"])
    }

    @Test("xcsift post-pass flags: --slow-threshold 0 omits the flag entirely")
    func xcsiftArgumentsThresholdDisabled() {
        // Given/When: the TOON pass of a run with `--slow-threshold 0`.
        let arguments = makeInvocation(slowThreshold: 0).xcsiftArguments
        // Then: no threshold flag at all.
        #expect(arguments == ["-w", "-f", "toon"])
        #expect(!arguments.contains("--slow-threshold"))
    }

    @Test("xcsift post-passes: never --xcbeautify — the input is armador's RAW xcodebuild tee")
    func xcsiftPassesNeverParseAsXcbeautify() {
        // Given: every shape the two passes take — slow listing on, off, custom; allowance on and off.
        let invocations = [TimeInterval(0), 1.0, 2.5].flatMap { threshold in
            [TimeInterval(0), TestInvocation.defaultAllowanceSeconds].map { allowance in
                makeInvocation(defaultAllowance: allowance, slowThreshold: threshold)
            }
        }

        for invocation in invocations {
            // When: the TOON pass and the summary pass arguments are built.
            let passes = [invocation.xcsiftArguments, invocation.xcsiftSummaryArguments]

            // Then: neither asks for xcbeautify parsing, which takes Swift Testing's `✔ Test "…" passed`
            // for an xcbeautify pass and reports the last started test as "did not complete".
            for arguments in passes {
                #expect(!arguments.contains("--xcbeautify"), "xcsift pass \(arguments) parses raw output")
            }
        }
    }

    @Test("xcsift post-pass flags: never -c (coverage is SwiftPM-only and cost ~14 s per suite)")
    func xcsiftArgumentsCarryNoCoverage() {
        // Given: the slow threshold off, default and custom.
        for threshold in [TimeInterval(0), 1.0, 2.5] {
            // When: the TOON pass is built.
            let arguments = makeInvocation(slowThreshold: threshold).xcsiftArguments
            // Then: no coverage flag in any spelling.
            #expect(!arguments.contains("-c"))
            #expect(!arguments.contains("--coverage"))
            #expect(!arguments.contains("--coverage-path"))
        }
    }

    @Test("xcsift post-pass flags: no -E and no -W — the suite's verdict is xcodebuild's exit code")
    func xcsiftArgumentsCarryNoGate() {
        // Given/When: the default TOON pass.
        let arguments = makeInvocation().xcsiftArguments
        // Then: no flag that would let xcsift decide the exit code, and no quiet mode.
        #expect(!arguments.contains("-E"))
        #expect(!arguments.contains("--exit-on-failure"))
        #expect(!arguments.contains("-W"))
        #expect(!arguments.contains("-q"))
    }

    @Test("the slow-test threshold is a named constant, and a negative value cannot invert it")
    func slowThresholdConstant() {
        // Given/When/Then: the default is 1 s, and a negative threshold clamps to 0 (off).
        #expect(TestInvocation.slowTestThresholdSeconds == 1.0)
        #expect(makeInvocation(slowThreshold: -3).slowThreshold == 0)
        #expect(!makeInvocation(slowThreshold: -3).xcsiftArguments.contains("--slow-threshold"))
    }

    @Test("the pre-run slow-tests line states the threshold, or names the option that switched it off")
    func slowThresholdBanner() {
        // Given/When/Then: the default line names 1.0 s; a zero threshold names the option.
        #expect(makeInvocation().slowThresholdSummary == "listing tests slower than 1.0 s")
        #expect(makeInvocation(slowThreshold: 0).slowThresholdSummary == "off (--slow-threshold 0)")
    }

    // MARK: - The per-test allowances (`--default-allowance` / `--max-allowance`)

    @Test("the allowances are named constants, matching the values the retired variables defaulted to")
    func allowanceConstants() {
        // Given/When/Then: the defaults are 120 s and 300 s, listed by `armador test --help`.
        #expect(TestInvocation.defaultAllowanceSeconds == 120)
        #expect(TestInvocation.maximumAllowanceSeconds == 300)
    }

    @Test("an explicit allowance pair reaches xcodebuild as whole seconds")
    func explicitAllowances() {
        // Given/When: a lane that widens both allowances.
        let arguments = makeInvocation(defaultAllowance: 240, maximumAllowance: 900).xcodebuildArguments

        // Then: xcodebuild is asked for those seconds, rendered whole (never `240.0`, which it
        // rejects), and the timeouts stay enabled.
        #expect(arguments.contains("-test-timeouts-enabled"))
        #expect(arguments.contains("240"))
        #expect(arguments.contains("900"))
        #expect(!arguments.contains("240.0"))
    }

    @Test("--default-allowance 0 omits that flag alone and leaves the maximum armed")
    func defaultAllowanceDisabled() throws {
        // Given/When: only the per-test default is zeroed.
        let arguments = makeInvocation(defaultAllowance: 0).xcodebuildArguments

        // Then: xcodebuild keeps its own default for the pair's first half, and the ceiling still binds.
        #expect(!arguments.contains("-default-test-execution-time-allowance"))
        #expect(arguments.contains("-maximum-test-execution-time-allowance"))
        let index = try #require(arguments.firstIndex(of: "-test-timeouts-enabled"))
        #expect(arguments[index + 1] == "YES")
    }

    @Test("zeroing BOTH allowances hands the per-test timeout back to xcodebuild entirely")
    func bothAllowancesDisabled() throws {
        // Given/When: the one way to switch per-test timeouts off — both options at 0.
        let arguments = makeInvocation(defaultAllowance: 0, maximumAllowance: 0).xcodebuildArguments

        // Then: `-test-timeouts-enabled NO`, and neither allowance flag is passed.
        let index = try #require(arguments.firstIndex(of: "-test-timeouts-enabled"))
        #expect(arguments[index + 1] == "NO")
        #expect(!arguments.contains("-default-test-execution-time-allowance"))
        #expect(!arguments.contains("-maximum-test-execution-time-allowance"))
    }

    @Test("a negative allowance cannot invert the bound — it clamps to 0")
    func negativeAllowanceClamps() {
        // Given/When/Then: a typo must never widen a bound past infinity.
        #expect(makeInvocation(defaultAllowance: -5).defaultAllowance == 0)
        #expect(makeInvocation(maximumAllowance: -5).maximumAllowance == 0)
    }

    @Test("the pre-run allowances line states both bounds, or names the options that switched them off")
    func allowanceBanner() {
        // Given/When/Then: both bounds, one off, then both off naming the two options.
        #expect(makeInvocation().allowanceSummary == "default 120 s · max 300 s")
        #expect(makeInvocation(defaultAllowance: 0).allowanceSummary == "default off · max 300 s")
        #expect(makeInvocation(defaultAllowance: 0, maximumAllowance: 0).allowanceSummary
            == "off (--default-allowance 0 --max-allowance 0)")
    }

    @Test("default scheme: the full workspace on every platform")
    func defaultSchemes() {
        // Given/When/Then: each platform's default scheme, from the placeholder facts a test run holds.
        #expect(TestInvocation.defaultScheme(for: .iOS) == "ExampleApp-Workspace")
        #expect(TestInvocation.defaultScheme(for: .visionOS) == "ExampleApp-Workspace")
        #expect(TestInvocation.defaultScheme(for: .macOS) == "ExampleApp-Workspace")
    }

    @Test("result bundle and raw log derive from the label")
    func labelledPaths() {
        // Given: the build directory.
        let buildDir = URL(fileURLWithPath: "/repo/build")
        // When/Then: an empty label gives the bare names, a label is appended after a dash.
        #expect(TestInvocation.resultBundleURL(label: "", buildDir: buildDir).lastPathComponent == "TestResults.xcresult")
        #expect(TestInvocation.resultBundleURL(label: "Unit", buildDir: buildDir).lastPathComponent
            == "TestResults-Unit.xcresult")
        #expect(TestInvocation.rawLogURL(label: "", buildDir: buildDir).lastPathComponent == "xcodebuild.log")
        #expect(TestInvocation.rawLogURL(label: "Snapshot", buildDir: buildDir).lastPathComponent
            == "xcodebuild-Snapshot.log")
    }
}
