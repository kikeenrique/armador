//
//  TestTuningOptions.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Which of `armador test`'s tuning options the caller TYPED (owner decision, 2026-09-30). A run that
//  forwards `-testPlan <Plan>` leaves parallelism, the per-test allowances and diagnostics collection
//  to the plan, and armador writes a tuning flag for it only when the caller asked for one explicitly —
//  so the invocation has to know "typed" apart from "defaulted", which the resolved numbers alone
//  cannot say. A run without `-testPlan` keeps armador's own defaults and ignores this set.
//

import Foundation

public struct TestTuningOptions: OptionSet, Sendable {
    /// `--max-workers` or `--no-parallel` on a simulator run: the caller decides whether the run uses
    /// clones, over the plan's per-target "Execute in parallel".
    public static let parallelism = TestTuningOptions(rawValue: 1 << 0)

    /// `--default-allowance`: the caller's per-test default allowance, over the plan's.
    public static let defaultAllowance = TestTuningOptions(rawValue: 1 << 1)

    /// `--max-allowance`: the caller's per-test maximum allowance, over the plan's.
    public static let maximumAllowance = TestTuningOptions(rawValue: 1 << 2)

    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The set a command line typed. Parallelism counts only on a simulator: native macOS tests run
    /// in-process, where `--max-workers` has never meant anything, so it overrides no plan there.
    ///
    /// - Parameters:
    ///   - simulator: Whether the run's platform is a simulator (iOS, visionOS).
    ///   - maxWorkers: The `--max-workers` value, or `nil` when not typed.
    ///   - noParallel: Whether `--no-parallel` was typed.
    ///   - defaultAllowance: The `--default-allowance` value, or `nil` when not typed.
    ///   - maxAllowance: The `--max-allowance` value, or `nil` when not typed.
    /// - Returns: The typed options.
    public static func typed(simulator: Bool,
                             maxWorkers: Int?,
                             noParallel: Bool,
                             defaultAllowance: Double?,
                             maxAllowance: Double?) -> TestTuningOptions {
        var options: TestTuningOptions = []
        if simulator, maxWorkers != nil || noParallel {
            options.insert(.parallelism)
        }
        if defaultAllowance != nil {
            options.insert(.defaultAllowance)
        }
        if maxAllowance != nil {
            options.insert(.maximumAllowance)
        }
        return options
    }

    /// Whether the forwarded `-testPlan` decides the run's parallelism — a plan was forwarded and no
    /// parallelism was typed — so armador resolves no worker cap and asks for no clones.
    ///
    /// - Parameters:
    ///   - arguments: The arguments forwarded to xcodebuild.
    ///   - typed: The typed options (``typed(simulator:maxWorkers:noParallel:defaultAllowance:maxAllowance:)``).
    /// - Returns: True when the plan decides.
    public static func planDecidesParallelism(arguments: [String], typed: TestTuningOptions) -> Bool {
        TestInvocation.testPlan(in: arguments) != nil && !typed.contains(.parallelism)
    }
}
