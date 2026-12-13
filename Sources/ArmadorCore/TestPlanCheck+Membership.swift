//
//  TestPlanCheck+Membership.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

public extension TestPlanCheck {
    /// The structural plan that runs a test kind's targets.
    static func planName(for kind: TestKind) -> String {
        switch kind {
        case .unit:
            "Logic"
        case .snapshot:
            "Snapshot"
        case .accessibility:
            "Accessibility"
        case .ui:
            "UITests"
        }
    }

    /// `<structural plan name>: <the test targets it must list>`, read off the folder convention the
    /// Tuist helpers encode (`<modules folder>/<Module>/Tests/` → `<Module>Tests`, …), because a new folder is
    /// what a developer creates first.
    ///
    /// A module is a directory that holds `Sources/` (``TestTreeFiles/isModule(folders:)``, the rule
    /// `test-matrix` shares), which keeps a directory outside the Tuist graph out of the derivation.
    static func expectedTargets(modules: [String: Set<String>]) -> [String: Set<String>] {
        var expected: [String: Set<String>] = Dictionary(uniqueKeysWithValues: structuralPlanNames.map { ($0, []) })
        for (module, folders) in modules where TestTreeFiles.isModule(folders: folders) {
            for kind in TestKind.allCases where folders.contains(kind.directory) {
                expected[planName(for: kind), default: []].insert("\(module)\(kind.directory)")
            }
        }
        return expected
    }

    /// Every target the folder convention implies is in exactly one structural plan: none missing, none
    /// surplus, none listed twice, and the four plans disjoint. A structural plan that does not exist is
    /// a problem only when the convention implies a target for it.
    static func membershipProblems(plans: [String: TestPlanFile],
                                   expected: [String: Set<String>],
                                   modulesDirectory: String = ModulesLocation.directory) -> [String] {
        var problems: [String] = []
        var seen: [String: String] = [:]
        for lane in structuralPlanNames {
            let want = expected[lane] ?? []
            guard let plan = plans[lane] else {
                if !want.isEmpty {
                    problems.append("\(lane).xctestplan does not exist, yet the folder convention implies \(want.sorted())")
                }
                continue
            }
            let listed = plan.targetNames
            let listedSet = Set(listed)
            if listedSet.count != listed.count {
                problems.append("\(lane).xctestplan lists a target twice: \(listed.sorted())")
            }
            let missing = want.subtracting(listedSet).sorted()
            let surplus = listedSet.subtracting(want).sorted()
            if !missing.isEmpty {
                problems.append("\(lane).xctestplan is missing \(missing) — those targets run in NO lane")
            }
            if !surplus.isEmpty {
                problems.append("\(lane).xctestplan lists \(surplus), which no \(modulesDirectory)/<Module>/ folder produces")
            }
            for name in listedSet.sorted() {
                if let other = seen[name] {
                    problems.append("\(name) is in both \(other) and \(lane) — a target belongs to one lane")
                } else {
                    seen[name] = lane
                }
            }
        }
        return problems
    }
}
