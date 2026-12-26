//
//  TestPlanCheck+OnRequest.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

public extension TestPlanCheck {
    /// The OnRequest plan lists UI-test targets only (`uiTargets`, the ones the folder convention
    /// implies), each once, and passes a launch argument the `UITests` plan does not pass.
    ///
    /// That argument is what its tests skip without, so an OnRequest plan that has none of its own would
    /// be the whole UI lane again. Which argument it is, is the app's to choose. A configuration's
    /// arguments REPLACE the plan's defaults, so one that passes any repeats the plan's own.
    static func onRequestProblems(onRequest: TestPlanFile,
                                  uiTests: TestPlanFile?,
                                  uiTargets: Set<String>,
                                  modulesDirectory: String = ModulesLocation.directory) -> [String] {
        var problems: [String] = []
        let plan = "the \(onRequestPlanName) plan"
        let listed = onRequest.targetNames
        if listed.isEmpty {
            problems.append("\(plan) lists no target")
        }
        if Set(listed).count != listed.count {
            problems.append("\(plan) lists a target twice: \(listed.sorted())")
        }
        let surplus = Set(listed).subtracting(uiTargets).sorted()
        if !surplus.isEmpty {
            problems.append("\(plan) lists \(surplus), which no \(modulesDirectory)/<Module>/\(TestKind.ui.directory)/ "
                + "folder produces — it holds UI-test targets only")
        }
        let shared = Set(uiTests?.defaultOptions.arguments ?? [])
        let own = onRequest.defaultOptions.arguments.filter { !shared.contains($0) }
        if own.isEmpty {
            problems.append("\(plan) passes no launch argument the \(TestKind.ui.directory) plan does not pass — "
                + "its tests need one to skip without, or it is the whole UI lane again")
        }
        for configuration in onRequest.configurations where !configuration.options.arguments.isEmpty {
            let dropped = own.filter { !configuration.options.arguments.contains($0) }
            if !dropped.isEmpty {
                problems.append("\(plan)'s \(configuration.name) configuration passes \(configuration.options.arguments), "
                    + "which replaces the plan's arguments and drops \(dropped)")
            }
        }
        return problems
    }

    /// One line per plan in `paths`, the repository-relative paths of the plans under a name outside
    /// ``planNames`` (``TestPlanLocation/unknownPlans(located:folderFiles:tuistDirectory:)``).
    ///
    /// The check finds a plan by its name, so under any other name its timeouts, its capture
    /// configuration and its targets would go unread while the command passes.
    static func unknownPlanProblems(paths: [String]) -> [String] {
        paths.sorted().map { path in
            "\(path) has a name armador does not know, so no rule reads it — the plans are "
                + "\(planNames.joined(separator: ", ")); UI tests run only on request go in \(onRequestPlanName)"
        }
    }
}
