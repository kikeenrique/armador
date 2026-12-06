//
//  TestPlanCheck+Options.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

public extension TestPlanCheck {
    /// No plan holds a test back by name: `selectedTests` / `skippedTests` rot silently, as a renamed
    /// test quietly stops being held back, or stops running (ADR-0028).
    static func identifierListProblems(_ plan: TestPlanFile) -> [String] {
        plan.entries.flatMap { entry in
            (entry.selectedTests.isEmpty ? [] : ["\(plan.name).xctestplan selects tests by name in \(entry.target)"])
                + (entry.skippedTests.isEmpty ? [] : ["\(plan.name).xctestplan skips tests by name in \(entry.target)"])
        }
    }

    /// The plan enables coverage, is the version Xcode writes, and spells every container
    /// `container:<projectName>`.
    ///
    /// Coverage lives in `defaultOptions` because `TestAction.testPlans(…)` takes no `options:`, so a
    /// plan that forgets it silently stops reporting. The plans live at the repository root so the one
    /// container spelling is right for both readers: Tuist resolves it relative to the manifest and
    /// silently drops a plan it cannot resolve (a green, empty lane), Xcode's editor relative to the
    /// plan file's own folder.
    static func optionsAndContainerProblems(_ plan: TestPlanFile, projectName: String) -> [String] {
        var problems: [String] = []
        let file = "\(plan.name).xctestplan"
        if plan.defaultOptions.codeCoverage != true {
            problems.append("\(file) does not enable codeCoverage")
        }
        if plan.version != 1 {
            problems.append("\(file) is version \(plan.version.map(String.init) ?? "absent"), not 1")
        }
        let container = "container:\(projectName)"
        for entry in plan.entries {
            if entry.containerPath != container {
                problems.append("\(file) spells \(entry.target)'s container as '\(entry.containerPath)', not "
                    + "'\(container)' — Tuist drops a plan whose container it cannot resolve, and the lane then runs nothing")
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
    /// failed test and any other spelling makes the plan unreadable; no repetition mode anywhere; and
    /// every target's parallelism stated explicitly as `parallel`.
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
        for entry in plan.entries where entry.parallelizable != parallel {
            problems.append("\(file) gives \(entry.target) parallelizable "
                + "\(entry.parallelizable.map(String.init) ?? "absent"), not \(parallel)")
        }
        return problems
    }
}
