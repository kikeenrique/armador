//
//  TestInvocationPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A `-testPlan` run takes its tuning from the plan (ADR-0004): armador writes no parallel, timeout,
//  allowance or diagnostics flag the caller did not type, and a typed option still overrides the plan.
//  The run without a plan is `TestInvocationTests`.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestInvocation with -testPlan")
struct TestInvocationPlanTests {
    /// The tuning flags armador may write — every one a `-testPlan` run leaves to the plan.
    private static let tuningFlags = [
        "-parallel-testing-enabled",
        "-maximum-parallel-testing-workers",
        "-test-timeouts-enabled",
        "-default-test-execution-time-allowance",
        "-maximum-test-execution-time-allowance",
        "-collect-test-diagnostics"
    ]

    private func makeInvocation(parallel: Bool = false,
                                workers: Int? = nil,
                                defaultAllowance: TimeInterval = TestInvocation.defaultAllowanceSeconds,
                                maximumAllowance: TimeInterval = TestInvocation.maximumAllowanceSeconds,
                                extraArguments: [String] = ["-testPlan", "UITests"],
                                explicitOptions: TestTuningOptions = []) -> TestInvocation {
        TestInvocation(
            scheme: "ExampleApp-Tests",
            destination: "platform=iOS Simulator,id=<udid>",
            workspace: URL(fileURLWithPath: "/repo/ExampleApp.xcworkspace"),
            resultBundle: URL(fileURLWithPath: "/repo/build/TestResults-UITests.xcresult"),
            parallel: parallel,
            workers: workers,
            defaultAllowance: defaultAllowance,
            maximumAllowance: maximumAllowance,
            extraArguments: extraArguments,
            explicitOptions: explicitOptions
        )
    }

    @Test("a -testPlan run with no typed option writes none of the tuning flags")
    func planRunWritesNoTuningFlags() {
        // Given: the shape every lane shim runs — a plan forwarded, no `--max-workers`, no allowance
        // typed, so `TestCommand` passes `parallel: false` and no explicit options.
        let invocation = makeInvocation()

        // When: the xcodebuild arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: not one tuning flag — parallelism, timeouts, allowances and diagnostics are the plan's —
        // and the plan itself is forwarded verbatim, last.
        for flag in Self.tuningFlags {
            #expect(!arguments.contains(flag), "a -testPlan run must leave \(flag) to the plan")
        }
        #expect(invocation.planOwnsTuning)
        #expect(arguments.suffix(2) == ["-testPlan", "UITests"])
        #expect(invocation.allowanceSummary == "from the test plan (UITests)")
    }

    @Test("a typed --max-workers of 2+ overrides the plan with clones and the cap")
    func typedWorkersRunClones() throws {
        // Given: `--max-workers=2` beside a plan — the caller asked for clones explicitly.
        let invocation = makeInvocation(parallel: true,
                                        workers: 2,
                                        extraArguments: ["-testPlan", "Logic"],
                                        explicitOptions: [.parallelism])

        // When: the arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: parallel testing on, capped at 2 — and the allowances and diagnostics stay the plan's.
        let index = try #require(arguments.firstIndex(of: "-parallel-testing-enabled"))
        #expect(arguments[index + 1] == "YES")
        let workers = try #require(arguments.firstIndex(of: "-maximum-parallel-testing-workers"))
        #expect(arguments[workers + 1] == "2")
        #expect(!arguments.contains("-test-timeouts-enabled"))
        #expect(!arguments.contains("-collect-test-diagnostics"))
    }

    @Test("a typed serial request overrides a plan with -parallel-testing-enabled NO")
    func typedSerialDisablesParallel() throws {
        // Given: `--max-workers=1` (or `--no-parallel`) beside a plan. Omitting the flag, as a run
        // without a plan does, would hand the choice straight back to the plan's setting.
        let invocation = makeInvocation(extraArguments: ["-testPlan", "Logic"], explicitOptions: [.parallelism])

        // When: the arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: parallel testing is switched OFF explicitly, with no worker count.
        let index = try #require(arguments.firstIndex(of: "-parallel-testing-enabled"))
        #expect(arguments[index + 1] == "NO")
        #expect(!arguments.contains("-maximum-parallel-testing-workers"))
    }

    @Test("a typed allowance overrides the plan's for that allowance alone")
    func typedDefaultAllowance() throws {
        // Given: `--default-allowance=240` beside a plan, the maximum untyped.
        let invocation = makeInvocation(defaultAllowance: 240, explicitOptions: [.defaultAllowance])

        // When: the arguments are built.
        let arguments = invocation.xcodebuildArguments

        // Then: timeouts on, the typed default written, the maximum left to the plan, no parallel flag.
        let enabled = try #require(arguments.firstIndex(of: "-test-timeouts-enabled"))
        #expect(arguments[enabled + 1] == "YES")
        let allowance = try #require(arguments.firstIndex(of: "-default-test-execution-time-allowance"))
        #expect(arguments[allowance + 1] == "240")
        #expect(!arguments.contains("-maximum-test-execution-time-allowance"))
        #expect(!arguments.contains("-parallel-testing-enabled"))
        #expect(invocation.allowanceSummary == "default 240 s · max from the test plan")
    }

    @Test("typing both allowances as 0 switches a plan's timeouts off")
    func bothTypedAllowancesZeroed() throws {
        // Given: `--default-allowance=0 --max-allowance=0` beside a plan — the one way to disarm.
        let invocation = makeInvocation(defaultAllowance: 0,
                                        maximumAllowance: 0,
                                        explicitOptions: [.defaultAllowance, .maximumAllowance])

        // When/Then: `-test-timeouts-enabled NO`, as without a plan.
        let arguments = invocation.xcodebuildArguments
        let enabled = try #require(arguments.firstIndex(of: "-test-timeouts-enabled"))
        #expect(arguments[enabled + 1] == "NO")
    }

    @Test("zeroing ONE typed allowance beside a plan keeps the timeouts on — the other is still the plan's")
    func oneTypedAllowanceZeroed() throws {
        // Given: `--default-allowance=0` alone beside a plan.
        let invocation = makeInvocation(defaultAllowance: 0, explicitOptions: [.defaultAllowance])

        // When/Then: the timeouts stay enabled and no allowance flag is written.
        let arguments = invocation.xcodebuildArguments
        let enabled = try #require(arguments.firstIndex(of: "-test-timeouts-enabled"))
        #expect(arguments[enabled + 1] == "YES")
        #expect(!arguments.contains("-default-test-execution-time-allowance"))
        #expect(!arguments.contains("-maximum-test-execution-time-allowance"))
    }

    @Test("without -testPlan, typed options are irrelevant — armador's defaults are written as before")
    func noPlanKeepsArmadorsDefaults() {
        // Given: a scheme run with no plan, with and without explicit options.
        let plain = makeInvocation(parallel: true, workers: 3, extraArguments: []).xcodebuildArguments
        let typed = makeInvocation(parallel: true,
                                   workers: 3,
                                   extraArguments: [],
                                   explicitOptions: [.parallelism, .defaultAllowance, .maximumAllowance])
            .xcodebuildArguments

        // When/Then: both carry every tuning flag, identically.
        for flag in Self.tuningFlags {
            #expect(plain.contains(flag), "a run without a plan keeps \(flag)")
        }
        #expect(plain == typed)
    }

    @Test("the plan is read off the forwarded arguments, the last -testPlan winning")
    func planIsReadOffTheArguments() {
        // Given/When/Then: the static reading `TestCommand` uses before the invocation exists agrees
        // with the invocation's own, and a dangling flag names no plan.
        #expect(TestInvocation.testPlan(in: ["-testPlan", "Logic", "-testPlan", "UITests"]) == "UITests")
        #expect(TestInvocation.testPlan(in: ["-only-testing:X", "-testPlan"]) == nil)
        #expect(TestInvocation.testPlan(in: []) == nil)
        #expect(makeInvocation(extraArguments: ["-testPlan", "Snapshot"]).testPlan == "Snapshot")
    }

    // MARK: - Which options count as typed

    /// `TestTuningOptions.typed` with every option untyped unless given.
    private func typed(simulator: Bool = true,
                       maxWorkers: Int? = nil,
                       noParallel: Bool = false,
                       defaultAllowance: Double? = nil,
                       maxAllowance: Double? = nil) -> TestTuningOptions {
        TestTuningOptions.typed(simulator: simulator,
                                maxWorkers: maxWorkers,
                                noParallel: noParallel,
                                defaultAllowance: defaultAllowance,
                                maxAllowance: maxAllowance)
    }

    @Test("a plain lane command line types nothing, so the plan decides parallelism")
    func plainLaneTypesNothing() {
        // Given: `armador test ios ExampleApp-Tests -testPlan UITests` — no tuning option.
        let options = typed()

        // When/Then: the set is empty and the plan decides.
        #expect(options.isEmpty)
        #expect(TestTuningOptions.planDecidesParallelism(arguments: ["-testPlan", "UITests"], typed: options))
        #expect(!TestTuningOptions.planDecidesParallelism(arguments: [], typed: options))
    }

    @Test("--max-workers or --no-parallel types parallelism on a simulator, never on macOS")
    func parallelismIsTypedOnlyOnASimulator() {
        // Given/When: the two parallelism options on iOS, and `--max-workers` on native macOS.
        let workers = typed(maxWorkers: 1)
        let serial = typed(noParallel: true)
        let macOS = typed(simulator: false, maxWorkers: 1)

        // Then: both simulator options override the plan; on macOS, where it never meant anything, it does not.
        #expect(workers == [.parallelism])
        #expect(serial == [.parallelism])
        #expect(macOS.isEmpty)
        #expect(!TestTuningOptions.planDecidesParallelism(arguments: ["-testPlan", "Logic"], typed: workers))
    }

    @Test("each allowance option is typed on its own")
    func allowancesAreTypedSeparately() {
        // Given/When: the default allowance alone on a simulator, the maximum alone on macOS.
        let base = typed(defaultAllowance: 240)
        let maximum = typed(simulator: false, maxAllowance: 900)

        // Then: each carries only its own member, on any platform.
        #expect(base == [.defaultAllowance])
        #expect(maximum == [.maximumAllowance])
    }
}
