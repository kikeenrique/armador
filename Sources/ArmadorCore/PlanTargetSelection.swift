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
/// run is narrowed with one `-only-testing:<target>` per plan target for its platform, as the gathered
/// facts declare it (`specs/build-and-commands.md` § Build once, test elsewhere). Pure: the plan and the
/// facts come in.
public enum PlanTargetSelection: Equatable, Sendable {
    /// The run keeps the caller's arguments as they are.
    case unchanged
    /// The run gains `arguments`; `line` says which targets they select and which are left out.
    case narrowed(arguments: [String], line: String)
    /// The run keeps the caller's arguments because a target cannot be judged; `warning` names it.
    case undecided(warning: String)
    /// The run can only fail on installs, so it must not start; `message` says why.
    case impossible(message: String)

    /// What each argument this selection adds starts with, before the target's name.
    private static let selectorPrefix = "-only-testing:"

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
        // The plan runs no test of a target it disables, so such a target is never selected, and whether the
        // facts know it does not matter.
        let disabled = planFile.entries.filter { !$0.isEnabled }.map(\.target)
        let enabled = planFile.entries.filter(\.isEnabled).map(\.target)
        let unknown = enabled.filter { targetPlatforms[$0] == nil }
        guard unknown.isEmpty else {
            return .undecided(warning: "⚠︎ test targets: the gathered facts have no \(unknown.joined(separator: ", ")), "
                + "which the \(plan) plan lists, so the run is not narrowed to the targets for \(platform.rawValue)")
        }
        let selected = enabled.filter { targetPlatforms[$0]?.contains(platform.rawValue) == true }
        let otherPlatforms = enabled.filter { !selected.contains($0) }
        guard !(otherPlatforms + disabled).isEmpty else {
            return .unchanged
        }
        guard !selected.isEmpty else {
            let targets = planTargets.map { target in
                let platforms = (targetPlatforms[target] ?? []).sorted().joined(separator: ", ")
                let state = disabled.contains(target) ? ", disabled in the plan" : ""
                return "\(target) (\(platforms.isEmpty ? "no platform" : platforms)\(state))"
            }
            let outcome = disabled.isEmpty ? "The run could only fail to install their test runners"
                : "The run could test nothing"
            return .impossible(message: "no \(disabled.isEmpty ? "" : "enabled ")test target of the \(plan) plan is for "
                + "\(platform.rawValue): \(targets.joined(separator: ", ")). \(outcome); nothing was run")
        }
        let leftOut = [(otherPlatforms, "not for \(platform.rawValue)"), (disabled, "disabled in the plan")]
            .filter { !$0.0.isEmpty }
            .map { "\($0.0.joined(separator: ", ")) (\($0.1))" }
        return .narrowed(arguments: selected.map { "\(selectorPrefix)\($0)" },
                         line: "▶ test targets: \(selected.joined(separator: ", ")) of the \(plan) plan; "
                             + "left out: \(leftOut.joined(separator: ", "))")
    }

    /// The line of a run with an `-only-testing` selector that executed no test. `added` holds the
    /// selectors a ``narrowed(arguments:line:)`` selection gave the run: with any, the caller typed none,
    /// so no identifier of theirs can be wrong.
    public static func nothingRanLine(added: [String]) -> String {
        guard !added.isEmpty else {
            return "❌ -only-testing matched 0 tests — nothing ran (filter identifier wrong?)."
        }
        let targets = added.map { $0.hasPrefix(selectorPrefix) ? String($0.dropFirst(selectorPrefix.count)) : $0 }
        return "❌ 0 tests ran in the plan's targets armador selected for the platform (\(targets.joined(separator: ", "))). "
            + "No -only-testing was typed: look at the plan's tag filters, at a typed -skip-testing and at the "
            + "platform guards in those targets' sources."
    }

    /// Whether the caller selected tests, in the one-dash or the two-dash spelling; a selector armador
    /// added beside theirs would widen the run.
    static func typesOnlyTesting(_ arguments: [String]) -> Bool {
        arguments.contains { $0.hasPrefix("-only-testing") || $0.hasPrefix("--only-testing") }
    }

    /// The platforms (`Platform` raw values) each gathered target declares, by target name; two
    /// projects' targets of one name count together, since `-only-testing:` names them both.
    public static func targetPlatforms(facts: GatheredFacts) -> [String: Set<String>] {
        var platforms: [String: Set<String>] = [:]
        for target in facts.projects.flatMap(\.targets) {
            platforms[target.name, default: []].formUnion(target.platforms)
        }
        return platforms
    }
}
