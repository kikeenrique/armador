//
//  PlanTargetSelection.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Which test targets of the forwarded plan a run without building selects.
///
/// An `.xctestproducts` bundle holds the test runners of every platform the plan's targets build for,
/// and `xcodebuild test-without-building` tries to install all of them on the run's one device: the
/// other platforms' runners fail to install and the run exits 65 with every test passing
/// (`reference/gotchas.md` § *A run without building installs every platform's test runner*). So such a
/// run is narrowed with one `-only-testing:<target>` per plan target built for its platform
/// (`specs/build-and-commands.md` § Build once, test elsewhere). Pure: the plan and the gathered facts
/// come in.
public enum PlanTargetSelection: Equatable, Sendable {
    /// The run keeps the caller's arguments as they are.
    case unchanged
    /// The run gains `arguments`; `line` says which targets they select and which are left out.
    case narrowed(arguments: [String], line: String)
    /// The run keeps the caller's arguments because a target cannot be judged; `warning` names it.
    case undecided(warning: String)
    /// The run can only fail on installs, so it must not start; `message` says why.
    case impossible(message: String)

    /// The selection for one run.
    ///
    /// - Parameters:
    ///   - mode: The run's build mode; only a run without building is narrowed.
    ///   - arguments: The xcodebuild arguments the caller forwarded. Any `-only-testing` among them is
    ///     the caller's own selection, and stands.
    ///   - planFile: The forwarded plan as read, or nil when its file could not be found or read.
    ///   - targetPlatforms: The platforms of each gathered target (``targetPlatforms(facts:)``).
    ///   - platform: The platform under test.
    public static func decide(mode: TestBuildMode,
                              arguments: [String],
                              planFile: TestPlanFile?,
                              targetPlatforms: [String: Set<String>],
                              platform: Platform) -> PlanTargetSelection {
        guard !mode.builds, !typesOnlyTesting(arguments),
              let plan = TestInvocation.testPlan(in: arguments), let planFile else {
            return .unchanged
        }
        let planTargets = planFile.targetNames
        let unknown = planTargets.filter { targetPlatforms[$0] == nil }
        guard unknown.isEmpty else {
            return .undecided(warning: "⚠︎ test targets: the gathered facts have no \(unknown.joined(separator: ", ")), "
                + "which the \(plan) plan lists, so the run is not narrowed to the targets built for \(platform.rawValue)")
        }
        let selected = planTargets.filter { targetPlatforms[$0]?.contains(platform.rawValue) == true }
        let leftOut = planTargets.filter { !selected.contains($0) }
        guard !leftOut.isEmpty else {
            return .unchanged
        }
        guard !selected.isEmpty else {
            let targets = planTargets.map { target in
                let platforms = (targetPlatforms[target] ?? []).sorted().joined(separator: ", ")
                return "\(target) (\(platforms.isEmpty ? "no platform" : platforms))"
            }
            return .impossible(message: "no test target of the \(plan) plan is built for \(platform.rawValue): "
                + "\(targets.joined(separator: ", ")). "
                + "The run could only fail to install their test runners; nothing was run")
        }
        return .narrowed(arguments: selected.map { "-only-testing:\($0)" },
                         line: "▶ test targets: \(selected.joined(separator: ", ")) of the \(plan) plan; "
                             + "left out: \(leftOut.joined(separator: ", ")) (not built for \(platform.rawValue))")
    }

    /// Whether the caller selected tests, in the one-dash or the two-dash spelling; a selector armador
    /// added beside theirs would widen the run.
    static func typesOnlyTesting(_ arguments: [String]) -> Bool {
        arguments.contains { $0.hasPrefix("-only-testing") || $0.hasPrefix("--only-testing") }
    }

    /// The platforms (`Platform` raw values) each gathered target builds for, by target name; two
    /// projects' targets of one name count together, since `-only-testing:` names them both.
    public static func targetPlatforms(facts: GatheredFacts) -> [String: Set<String>] {
        var platforms: [String: Set<String>] = [:]
        for target in facts.projects.flatMap(\.targets) {
            platforms[target.name, default: []].formUnion(target.platforms)
        }
        return platforms
    }
}
