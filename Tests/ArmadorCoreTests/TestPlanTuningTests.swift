//
//  TestPlanTuningTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// Every lane's tuning lives in its test plan (ADR-0028): a `-testPlan` run gets no tuning flag the
/// caller did not type (`TestInvocation.planOwnsTuning`), so a plan that loses its parallelism, timeouts
/// or diagnostics policy changes the lane silently. This suite makes each of those a red test.
///
/// The keys are Xcode's plan model's. `diagnosticCollectionPolicy` takes the policy's own capitalised
/// description (`Never`): Xcode compares it exactly, and `never` or xcodebuild's `on-failure` spelling
/// makes the plan unreadable before any test runs. The plans are read through `#filePath`.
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

    /// Whether each lane's targets "Execute in parallel": only Logic runs on clones; UITests is serial
    /// because two RealityViews must never be co-resident (`specs/testing-strategy.md` § UI-test lane).
    /// Internal, not private: `@Test(arguments:)` evaluates its collection outside the type's own
    /// access context.
    static let parallelByPlan: [(plan: String, parallel: Bool)] = [
        (plan: "Logic", parallel: true),
        (plan: "Snapshot", parallel: false),
        (plan: "Accessibility", parallel: false),
        (plan: "UITests", parallel: false),
        (plan: "Contract", parallel: false),
        (plan: "Showcase", parallel: false)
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

        // When/Then: `Never` diagnostics (exactly that spelling), because the on-failure default can
        // stall after every failed test; and no repetition mode anywhere, in the defaults or a
        // configuration — no test plan repeats a test (AGENTS.md § CI/CD Pipeline).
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
