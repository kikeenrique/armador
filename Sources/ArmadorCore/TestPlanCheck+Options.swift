//
//  TestPlanCheck+Options.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

public extension TestPlanCheck {
    /// The plan option that sets the Swift Testing and XCTest interoperability mode: Xcode's plan model
    /// reads it as one of `none`, `limited`, `complete` and `strict`, and takes `limited` when it is
    /// absent.
    static let interopModeKey = "testInteropMode"
    /// The mode every plan sets: an assertion of the other framework that fails, fails its test.
    /// `limited` only records a warning on a test that passes; `strict` stops the runner at any use of
    /// XCTest's API in a Swift Testing test, a helper that passes included.
    static let interopMode = "complete"

    /// No plan disables a target it lists: one unticked in Xcode's plan editor (`"enabled" : false`; an
    /// absent key means enabled) still counts as a member, while its tests do not run and the run stays green.
    static func disabledTargetProblems(_ plan: TestPlanFile) -> [String] {
        plan.entries.filter { !$0.isEnabled }.map { entry in
            "\(plan.name).xctestplan disables \(entry.target), so the plan runs none of its tests and stays green — "
                + "enable it, or remove the entry if the target is gone; a test held back for a reason is skipped "
                + "in its source, with the reason, never by the plan"
        }
    }

    /// No plan holds a test back by name: `selectedTests` / `skippedTests` rot silently, as a renamed
    /// test quietly stops being held back, or stops running (ADR-0004).
    static func identifierListProblems(_ plan: TestPlanFile) -> [String] {
        plan.entries.flatMap { entry in
            (entry.selectedTests.isEmpty ? [] : ["\(plan.name).xctestplan selects tests by name in \(entry.target)"])
                + (entry.skippedTests.isEmpty ? [] : ["\(plan.name).xctestplan skips tests by name in \(entry.target)"])
        }
    }

    /// The plan enables coverage, is the version Xcode writes, and spells every container
    /// `container:<projectName>`: the check for a plan at the root beside the one project, used when the
    /// gathered projects are not given.
    ///
    /// Coverage lives in `defaultOptions` because `TestAction.testPlans(…)` takes no `options:`, so a
    /// plan that forgets it silently stops reporting. A plan beside the manifest that lists it has one
    /// container spelling right for both readers: Tuist resolves it relative to the manifest and
    /// silently drops a plan it cannot resolve (a green, empty lane), Xcode's editor relative to the
    /// plan file's own folder.
    static func optionsAndContainerProblems(_ plan: TestPlanFile, projectName: String) -> [String] {
        let container = "container:\(projectName)"
        return optionsProblems(plan) { entry in
            entry.containerPath == container ? nil
                : "\(plan.name).xctestplan spells \(entry.target)'s container as '\(entry.containerPath)', not "
                + "'\(container)' — Tuist drops a plan whose container it cannot resolve, and the lane then runs nothing"
        }
    }

    /// The plan enables coverage, is the version Xcode writes, and each target's container, read from
    /// the plan's folder at `planPath` (``TestPlanLocation/resolvedContainer(_:planPath:)``), is one of
    /// the gathered projects' `.xcodeproj` in `containers` and holds that target, so the plan points at
    /// what the scheme really generates instead of a fixed spelling.
    static func optionsAndContainerProblems(_ plan: TestPlanFile,
                                            planPath: String,
                                            containers: [String: Set<String>]) -> [String] {
        optionsProblems(plan) { entry in
            let file = "\(plan.name).xctestplan"
            guard let container = TestPlanLocation.resolvedContainer(entry.containerPath, planPath: planPath),
                  let targets = containers[container] else {
                return "\(file) spells \(entry.target)'s container as '\(entry.containerPath)', which from \(planPath) "
                    + "names no generated project (\(containers.keys.sorted().joined(separator: ", "))) — "
                    + "Tuist drops a plan whose container it cannot resolve, and the lane then runs nothing"
            }
            return targets.contains(entry.target) ? nil
                : "\(file) names \(entry.target) in \(container), which has no such target"
        }
    }

    /// The options every plan carries whatever its containers: coverage and the format version, then for
    /// each target the problem `containerProblem` finds, if any, and an empty identifier.
    private static func optionsProblems(_ plan: TestPlanFile,
                                        containerProblem: (TestPlanFile.Entry) -> String?) -> [String] {
        var problems: [String] = []
        let file = "\(plan.name).xctestplan"
        if plan.defaultOptions.codeCoverage != true {
            problems.append("\(file) does not enable codeCoverage")
        }
        if plan.version != 1 {
            problems.append("\(file) is version \(plan.version.map(String.init) ?? "absent"), not 1")
        }
        for entry in plan.entries {
            if let problem = containerProblem(entry) {
                problems.append(problem)
            }
            if entry.identifier.isEmpty {
                problems.append("\(file) gives \(entry.target) an empty identifier")
            }
        }
        return problems
    }

    /// The plan carries its lane's tuning, since a `-testPlan` run gets no tuning flag the caller did not
    /// type (`TestInvocation.planOwnsTuning`): per-test timeouts on at armador's own allowances, so the
    /// near-allowance warning measures against the allowance the plan really applies; diagnostics
    /// collection `Never`, exactly that spelling, because the on-failure default can stall after every
    /// failed test and any other spelling makes the plan unreadable; no repetition mode anywhere; the
    /// interoperability mode ``interopMode`` in the defaults and in no configuration changed, so a helper
    /// of the other framework still fails the test it guards; and every target's parallelism stated
    /// explicitly as `parallel`.
    static func tuningProblems(_ plan: TestPlanFile, parallel: Bool) -> [String] {
        var problems: [String] = []
        let file = "\(plan.name).xctestplan"
        let options = plan.defaultOptions
        if options.testTimeoutsEnabled != true {
            problems.append("\(file) does not enable test timeouts")
        }
        if options.defaultTestExecutionTimeAllowance != TestInvocation.defaultAllowanceSeconds {
            problems.append("\(file)'s default allowance is not \(TestInvocation.defaultAllowanceSeconds) s")
        }
        if options.maximumTestExecutionTimeAllowance != TestInvocation.maximumAllowanceSeconds {
            problems.append("\(file)'s maximum allowance is not \(TestInvocation.maximumAllowanceSeconds) s")
        }
        if options.diagnosticCollectionPolicy != "Never" {
            problems.append("\(file) does not set diagnosticCollectionPolicy to Never")
        }
        if let mode = options.testRepetitionMode {
            problems.append("\(file) repeats tests (\(mode))")
        }
        for configuration in plan.configurations where configuration.options.testRepetitionMode != nil {
            problems.append("\(file)'s \(configuration.name) repeats tests")
        }
        if options.testInteropMode != interopMode {
            problems.append("\(file) does not set \(interopModeKey) to \(interopMode) — an assertion of the other "
                + "test framework would only warn, and its test pass")
        }
        for configuration in plan.configurations {
            if let mode = configuration.options.testInteropMode, mode != interopMode {
                problems.append("\(file)'s \(configuration.name) sets \(interopModeKey) to \(mode), not \(interopMode)")
            }
        }
        for entry in plan.entries where entry.parallelizable != parallel {
            problems.append("\(file) gives \(entry.target) parallelizable "
                + "\(entry.parallelizable.map(String.init) ?? "absent"), not \(parallel)")
        }
        return problems
    }
}
