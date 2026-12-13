//
//  TestMatrixDocument+TargetsTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  § *Test targets by kind*: one row per kind of test target and per tag-selecting plan, with the
//  destinations and the minimum OS the manifests declare, and — in a separate column, so the two are
//  not read as one — the OS the lanes test on, from `mise.toml`'s simulator pins.
//

import ReleaseCore

extension TestMatrixDocument {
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
            let manifest = matrix.manifests[kind]
            let target: String
            let modules: Int
            let plan: String
            switch row {
            case .kind:
                target = "`<Module>\(kind.directory)`"
                modules = matrix.modules[kind]?.count ?? 0
                plan = plans(running: kind)
                    .map { plan in
                        let skipped = Self.tags(skipped: plan)
                        return skipped.isEmpty ? "`\(plan.name)`" : "`\(plan.name)` (skips \(skipped))"
                    }
                    .joined(separator: ", ")
            case let .taggedPlan(name):
                let file = matrix.plans.first { $0.name == name }
                let targets = file?.entries.map { "`\($0.target)`" } ?? []
                let tags = file.map(Self.tags(selected:)) ?? ""
                target = "the tests tagged \(tags) in \(targets.joined(separator: ", "))"
                modules = targets.count
                plan = "`\(name)` (selects \(tags))"
            }
            lines.append(Self.row([
                Self.kindColumn(kind, row: row), target, "\(modules)",
                manifest.map { $0.destinations.map(Self.destinationName).joined(separator: ", ") } ?? "?",
                manifest.map(minimumOS) ?? "?",
                manifest.map(testedOn) ?? "?",
                plan
            ]))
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

    /// `iOS 26.0 · macOS 26.0 · visionOS 26.0` for the platforms the targets build for.
    func minimumOS(_ manifest: TestKindManifest) -> String {
        matrix.platforms
            .filter(manifest.platforms.contains)
            .map { platform in
                "\(Self.name(of: platform)) \(manifest.deploymentTargets[platform] ?? "?")"
            }
            .joined(separator: " · ")
    }

    /// What each platform the targets build for is tested on.
    func testedOn(_ manifest: TestKindManifest) -> String {
        matrix.platforms
            .filter(manifest.platforms.contains)
            .map { platform in
                matrix.pins?.testedOn(platform) ?? "?"
            }
            .joined(separator: " · ")
    }
}
