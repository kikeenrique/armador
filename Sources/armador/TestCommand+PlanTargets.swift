//
//  TestCommand+PlanTargets.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A run without building narrowed to the plan's targets built for its platform (`PlanTargetSelection`;
//  specs/build-and-commands.md § Build once, test elsewhere), and the reading of the plan file the run
//  names. Internal rather than private only because they live in their own file.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

extension TestCommand {
    /// This command, its forwarded arguments followed by the selectors `PlanTargetSelection` adds, so
    /// every later reader of the arguments sees them as if the caller had typed them. Prints what it
    /// selected, or why it could not judge; stops with exit 64, before anything is booted or run, when no
    /// target of the plan is built for the platform.
    func narrowedToPlanTargets(root: URL) throws -> TestCommand {
        let mode = resolvedBuildMode(root: root)
        // Only a run without building reads the plan here; any other reads it once, later.
        guard !mode.builds, let named = namedPlanFile(root: root) else {
            return self
        }
        let selection = PlanTargetSelection.decide(mode: mode,
                                                   arguments: xcodebuildArguments,
                                                   planFile: named.plan,
                                                   targetPlatforms: PlanTargetSelection.targetPlatforms(facts: named.facts),
                                                   platform: platform)
        switch selection {
        case .unchanged:
            return self
        case let .narrowed(arguments, line):
            ArmadorLog.diagnostics.info("\(line)")
            var command = self
            command.xcodebuildArguments += arguments
            return command
        case let .undecided(warning):
            ArmadorLog.diagnostics.warning("\(warning)")
            return self
        case let .impossible(message):
            ArmadorLog.diagnostics.error("✗ \(message)")
            throw ExitCode(64)
        }
    }

    /// The plan the forwarded `-testPlan` names, with the facts that placed it. The plan is found as
    /// `check-test-plans` finds it: where a generated scheme places it, else in the Tuist folder. Nil when
    /// no plan is forwarded, or when the facts or the plan cannot be read.
    func namedPlanFile(root: URL) -> (plan: TestPlanFile, facts: GatheredFacts)? {
        guard let name = TestInvocation.testPlan(in: xcodebuildArguments),
              let facts = try? FactsAccess.store().load() else {
            return nil
        }
        let paths = TuistManifestPaths(facts: facts,
                                       tuistFolder: TuistFolder.helpersFolder(root: root,
                                                                              tuistDirectory: facts.tuistDirectory))
        let path = TestPlanLocation.path(of: name, located: TestPlanLocation.paths(facts: facts), paths: paths)
        guard let json = try? String(contentsOf: root.appendingPathComponent(path), encoding: .utf8),
              let plan = try? TestPlanFile(name: name, json: json) else {
            return nil
        }
        return (plan, facts)
    }
}
