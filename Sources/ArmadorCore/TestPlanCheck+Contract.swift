//
//  TestPlanCheck+Contract.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

public extension TestPlanCheck {
    /// The Contract plan filters by one tag alone, never by a hand-narrowed target list, and the Logic
    /// plan skips that tag on every target so the push gate stays offline.
    ///
    /// The tag is the one the Contract plan's entries select. Every entry carries the include filter,
    /// since an entry without one would drag that whole target's untagged tests into the live run; and
    /// one Logic entry without the skip is enough to put a live-network suite back on the push gate,
    /// where a third-party outage would red an unrelated change.
    static func contractProblems(contract: TestPlanFile,
                                 logic: TestPlanFile?,
                                 knownTargets: Set<String>,
                                 modulesDirectory: String = ModulesLocation.directory) -> [String] {
        guard !contract.entries.isEmpty else {
            return ["the Contract plan must list at least one target"]
        }
        var problems: [String] = []
        var tags: [String] = []
        for entry in contract.entries {
            if entry.selectedTags.isEmpty {
                problems.append("\(entry.target) has no selectedTags in the Contract plan")
            } else if entry.selectedTags.count != 1 {
                problems.append("\(entry.target) selects \(entry.selectedTags) rather than exactly one tag")
            } else {
                tags.append(entry.selectedTags[0])
            }
            if !entry.skippedTags.isEmpty {
                problems.append("\(entry.target) also carries skippedTags in the Contract plan")
            }
            if !knownTargets.contains(entry.target) {
                problems.append("the Contract plan lists \(entry.target), which no \(modulesDirectory)/<Module>/ folder produces")
            }
        }
        let distinct = Array(Set(tags)).sorted()
        guard distinct.count == 1, let tag = distinct.first else {
            if distinct.count > 1 {
                problems.append("the Contract plan selects different tags on different targets: \(distinct)")
            }
            return problems
        }
        for entry in logic?.entries ?? [] {
            if entry.skippedTags.isEmpty {
                problems.append("\(entry.target) has no skippedTags in the Logic plan")
            } else if !entry.skippedTags.contains(tag) {
                problems.append("\(entry.target) skips \(entry.skippedTags), which does not include \(tag)")
            }
            if !entry.selectedTags.isEmpty {
                problems.append("\(entry.target) carries selectedTags in the Logic plan — it would narrow the gate")
            }
        }
        return problems
    }
}
