//
//  TestMatrixDocument+TargetsTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  § *Test targets by kind*: one row per kind of test target and per tag-selecting plan, with the
//  destinations and the minimum OS the manifests declare, and — in a separate column, so the two are
//  not read as one — the OS the lanes test on, from `mise.toml`'s simulator pins. A row whose targets do
//  not all build alike is one row per group of targets that do, with the group's gathered values.
//

import ReleaseCore

extension TestMatrixDocument {
    /// Targets of one row that build alike.
    struct TargetGroup {
        /// What they build for; nil when neither the facts nor the kind's manifest say.
        let build: TestTargetBuild?
        /// Their names, in the row's order.
        let targets: [String]
    }

    /// How many targets a smaller group names before it counts the rest.
    private static let namedTargets = 3

    /// The per-kind targets table.
    var targetsTable: String {
        var lines = Self.header([
            "Kind",
            "Test target",
            "Modules",
            "Destinations",
            "Minimum OS (deployment target)",
            "Tested on (simulator OS)",
            "Plan"
        ])
        for row in rows {
            let kind = kind(of: row)
            let targets = targets(of: row)
            let plan = planColumn(of: row)
            let groups = targetGroups(targets, kind: kind)
            guard groups.count > 1 else {
                // The kind's call speaks for every target, in the order the manifest writes.
                let manifest = matrix.manifests[kind]
                let build = buildColumns(destinations: manifest?.destinations ?? [],
                                         platforms: manifest?.platforms ?? [],
                                         versions: manifest?.deploymentTargets ?? [:])
                let cells = [Self.kindColumn(kind, row: row), targetColumn(of: row, targets: targets), "\(targets.count)"]
                lines.append(Self.row(cells + build + [plan]))
                continue
            }
            for (index, group) in groups.enumerated() {
                let target = index == 0
                    ? targetColumn(of: row, targets: group.targets)
                    : smallerGroupColumn(of: row, targets: group.targets)
                let build = buildColumns(destinations: group.build?.destinations ?? [],
                                         platforms: group.build?.platforms ?? [],
                                         versions: group.build?.deploymentTargets ?? [:])
                lines.append(Self.row([Self.kindColumn(kind, row: row), target, "\(group.targets.count)"] + build + [plan]))
            }
        }
        return lines.joined(separator: "\n")
    }

    /// The kind column of a row: the kind, or the tag-selecting plan's name.
    static func kindColumn(_ kind: TestKind, row: TestMatrix.Row) -> String {
        switch row {
        case .kind:
            kind.title
        case let .taggedPlan(name):
            name
        }
    }

    /// `targets` as code spans, the first ones by name and a count of the rest.
    static func shortList(_ targets: [String]) -> String {
        let named = targets.sorted().prefix(namedTargets).map { "`\($0)`" }.joined(separator: ", ")
        let rest = targets.count - namedTargets
        return rest > 0 ? "\(named) and \(rest) more" : named
    }

    /// The names of the targets a row covers: the kind's, by module, or those its plan lists.
    func targets(of row: TestMatrix.Row) -> [String] {
        switch row {
        case let .kind(kind):
            (matrix.modules[kind] ?? []).map { $0 + kind.directory }
        case let .taggedPlan(name):
            matrix.plans.first { $0.name == name }?.targetNames ?? []
        }
    }

    /// `targets` in groups that build alike: the largest first, then the one with more platforms, then by
    /// its first target's name.
    func targetGroups(_ targets: [String], kind: TestKind) -> [TargetGroup] {
        let byBuild = Dictionary(grouping: targets) { target in
            matrix.build(of: target, kind: TestKind.of(target: target)?.kind ?? kind)
        }
        return byBuild.map { TargetGroup(build: $0.key, targets: $0.value) }.sorted { lhs, rhs in
            (rhs.targets.count, rhs.build?.platforms.count ?? 0, lhs.targets.min() ?? "")
                < (lhs.targets.count, lhs.build?.platforms.count ?? 0, rhs.targets.min() ?? "")
        }
    }

    /// The target column of a whole row, or of its largest group: the kind's pattern, or the plan's tags and
    /// every target.
    private func targetColumn(of row: TestMatrix.Row, targets: [String]) -> String {
        switch row {
        case let .kind(kind):
            "`<Module>\(kind.directory)`"
        case let .taggedPlan(name):
            "the tests tagged \(selectedTags(ofPlan: name)) in \(targets.map { "`\($0)`" }.joined(separator: ", "))"
        }
    }

    /// The target column of a group that is not its row's largest: its targets' names.
    private func smallerGroupColumn(of row: TestMatrix.Row, targets: [String]) -> String {
        switch row {
        case .kind:
            Self.shortList(targets)
        case let .taggedPlan(name):
            "the tests tagged \(selectedTags(ofPlan: name)) in \(Self.shortList(targets))"
        }
    }

    /// The plan column of a row: the plans that run the kind, or the tag-selecting plan.
    private func planColumn(of row: TestMatrix.Row) -> String {
        switch row {
        case let .kind(kind):
            plans(running: kind)
                .map { plan in
                    let skipped = Self.tags(skipped: plan)
                    return skipped.isEmpty ? "`\(plan.name)`" : "`\(plan.name)` (skips \(skipped))"
                }
                .joined(separator: ", ")
        case let .taggedPlan(name):
            "`\(name)` (selects \(selectedTags(ofPlan: name)))"
        }
    }

    /// The tags the plan named `name` selects, as code spans.
    private func selectedTags(ofPlan name: String) -> String {
        matrix.plans.first { $0.name == name }.map(Self.tags(selected:)) ?? ""
    }

    /// The destinations, minimum OS and tested-on columns, the last two over the app's platforms among
    /// `platforms`; `?` in each when `destinations` is empty, which means not known: neither a manifest nor a
    /// gathered target is read without one.
    private func buildColumns(destinations: [String],
                              platforms: Set<Platform>,
                              versions: [Platform: String]) -> [String] {
        guard !destinations.isEmpty else {
            return ["?", "?", "?"]
        }
        let shown = matrix.platforms.filter(platforms.contains)
        return [
            destinations.map(Self.destinationName).joined(separator: ", "),
            shown.map { "\(Self.name(of: $0)) \(versions[$0] ?? "?")" }.joined(separator: " · "),
            shown.map { matrix.pins?.testedOn($0) ?? "?" }.joined(separator: " · ")
        ]
    }
}
