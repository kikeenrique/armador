//
//  TestPlanTuningTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The tuning guard (owner decision, 2026-09-30): **every lane's tuning lives in its test plan**, and
//  `armador test` writes no tuning flag for a `-testPlan` run unless the caller typed one
//  (`TestInvocation.planOwnsTuning`). So the plan files are now the only place a lane's parallelism,
//  per-test timeouts and diagnostics policy are written, and a plan that loses one of them changes the
//  lane silently — a UI plan flipped to "Execute in parallel" co-hosts two RealityViews again, a plan
//  without timeouts lets a hang run to the CI service's cap, a plan without `diagnosticCollectionPolicy`
//  waits out the 600 s collection stall after every red test. This suite makes each of those a red test.
//
//  The keys are the ones Xcode 27's plan model uses (`IDETestPlan` options: `testTimeoutsEnabled`,
//  `defaultTestExecutionTimeAllowance`, `maximumTestExecutionTimeAllowance`, `diagnosticCollectionPolicy`,
//  `testRepetitionMode`; `parallelizable` per test target). `diagnosticCollectionPolicy` takes the
//  policy's own description — `Never`, `Always`, capitalised — and nothing else: Xcode compares the
//  string exactly, and a plan carrying `never` or xcodebuild's `on-failure` spelling fails with "the test
//  plan could not be read" before a single test runs (observed 2026-09-30 on Xcode 27.0). It reads the
//  plans through `#filePath`, like `TestPlanMembershipTests`.
//

import ArmadorCore
import Foundation
import Testing

@Suite("Test plan tuning")
struct TestPlanTuningTests {
    // MARK: - The plan file's tuning fields

    private struct TestPlan: Decodable {
        var configurations: [Configuration]
        var defaultOptions: Options
        var testTargets: [Entry]
    }

    private struct Configuration: Decodable {
        var name: String
        var options: Options
    }

    private struct Options: Decodable {
        var testTimeoutsEnabled: Bool?
        var defaultTestExecutionTimeAllowance: Double?
        var maximumTestExecutionTimeAllowance: Double?
        var diagnosticCollectionPolicy: String?
        var testRepetitionMode: String?
    }

    private struct Entry: Decodable {
        var parallelizable: Bool?
        var target: TargetReference
    }

    private struct TargetReference: Decodable {
        var name: String
    }

    /// Whether each lane's targets "Execute in parallel" — the lane's run shape before 2026-09-30,
    /// moved into the plan: Logic ran on the memory-capped clones; Snapshot, Accessibility and Contract
    /// ran their lanes' `--max-workers=1`, i.e. direct on the device; UITests runs serially because two
    /// RealityViews must never be co-resident (`specs/testing-strategy.md` § UI-test lane).
    /// Internal, not private: `@Test(arguments:)` evaluates its collection outside the type's own
    /// access context.
    static let parallelByPlan: [(plan: String, parallel: Bool)] = [
        (plan: "Logic", parallel: true),
        (plan: "Snapshot", parallel: false),
        (plan: "Accessibility", parallel: false),
        (plan: "UITests", parallel: false),
        (plan: "Contract", parallel: false)
    ]

    /// The repository root, climbed from this file: `…/Projects/tools/Armador/Tests/ArmadorCoreTests/<this>`.
    private static var repositoryRoot: URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // ArmadorCoreTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // Armador
            .deletingLastPathComponent() // tools
            .deletingLastPathComponent() // Projects
            .deletingLastPathComponent() // repository root
    }

    private static func loadPlan(named name: String) throws -> TestPlan {
        let data = try Data(contentsOf: repositoryRoot.appendingPathComponent("\(name).xctestplan"))
        return try JSONDecoder().decode(TestPlan.self, from: data)
    }

    // MARK: - Tests

    @Test("every plan enables the per-test timeouts at armador's own allowances",
          arguments: TestPlanTuningTests.parallelByPlan.map(\.plan))
    func timeoutsMatchTheConstants(planName: String) throws {
        // Given: one plan's default options.
        let options = try Self.loadPlan(named: planName).defaultOptions

        // When/Then: timeouts are on, at the same 120/300 s armador writes for a run with no plan — so
        // the near-allowance warning, which reads `TestInvocation.defaultAllowanceSeconds`, measures
        // against the allowance the plan really applies.
        #expect(options.testTimeoutsEnabled == true, "\(planName).xctestplan does not enable test timeouts")
        #expect(options.defaultTestExecutionTimeAllowance == TestInvocation.defaultAllowanceSeconds,
                "\(planName).xctestplan's default allowance is not \(TestInvocation.defaultAllowanceSeconds) s")
        #expect(options.maximumTestExecutionTimeAllowance == TestInvocation.maximumAllowanceSeconds,
                "\(planName).xctestplan's maximum allowance is not \(TestInvocation.maximumAllowanceSeconds) s")
    }

    @Test("every plan switches diagnostics collection off and repeats no test",
          arguments: TestPlanTuningTests.parallelByPlan.map(\.plan))
    func noDiagnosticsNoRepetition(planName: String) throws {
        // Given: one plan, its defaults and every configuration.
        let plan = try Self.loadPlan(named: planName)

        // When/Then: `Never` diagnostics (exactly that spelling — see the header) — the on-failure
        // default stalls 600 s per failed test on the 27.0 runtimes — and no repetition mode anywhere:
        // no lane retries a test (owner decision, 2026-09-30), and a configuration could reintroduce
        // one past the defaults.
        #expect(plan.defaultOptions.diagnosticCollectionPolicy == "Never",
                "\(planName).xctestplan does not set diagnosticCollectionPolicy to Never")
        #expect(plan.defaultOptions.testRepetitionMode == nil,
                "\(planName).xctestplan repeats tests (\(plan.defaultOptions.testRepetitionMode ?? ""))")
        for configuration in plan.configurations {
            #expect(configuration.options.testRepetitionMode == nil,
                    "\(planName).xctestplan's \(configuration.name) repeats tests")
        }
    }

    @Test("every target of a plan carries the lane's parallelism explicitly",
          arguments: TestPlanTuningTests.parallelByPlan)
    func parallelismPerTarget(lane: (plan: String, parallel: Bool)) throws {
        // Given: one plan and the parallelism its lane runs with.
        let plan = try Self.loadPlan(named: lane.plan)
        try #require(!plan.testTargets.isEmpty, "\(lane.plan).xctestplan lists no target")

        // When/Then: every target states it — explicitly, so the file says what the lane does rather
        // than leaning on an editor default — and every target agrees.
        for entry in plan.testTargets {
            #expect(entry.parallelizable == lane.parallel,
                    """
                    \(lane.plan).xctestplan gives \(entry.target.name) parallelizable \
                    \(entry.parallelizable.map(String.init) ?? "absent"), not \(lane.parallel)
                    """)
        }
    }
}
