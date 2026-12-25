//
//  SwiftLintConfigCheck+SharedRules.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The checks that an app's lint file keeps the shared rules armador writes to `.armador/swiftlint.yml`.
///
/// SwiftLint merges a parent's opt-in rules, thresholds and custom rules into the child, but lets the
/// child drop them without a word: an `only_rules` list runs the rules it names and nothing else, a rule
/// (or `custom_rules`) under `disabled_rules` is off, and a key under the child's own `custom_rules`
/// replaces the parent's.
extension SwiftLintConfigCheck {
    /// The `parent_config` an app's root lint file gives to take the shared rules.
    public static let sharedParent = SupportFiles.swiftlintPath

    /// Whether `parentConfig`, read relative to the folder of the config at `configURL` as SwiftLint
    /// reads it, is the shared rules' file under `root`.
    public static func namesSharedParent(parentConfig: String?, configURL: URL, root: URL) -> Bool {
        guard let parentConfig else {
            return false
        }
        let resolved = URL(fileURLWithPath: parentConfig, relativeTo: configURL.deletingLastPathComponent())
        return resolved.standardizedFileURL.path == root.appendingPathComponent(sharedParent).standardizedFileURL.path
    }

    /// The folder of the config at `configURL`, relative to `root` (empty for the root itself): SwiftLint
    /// reads the config's paths from there.
    public static func folder(of configURL: URL, root: URL) -> String {
        let folder = configURL.deletingLastPathComponent().standardizedFileURL.pathComponents
        let base = root.standardizedFileURL.pathComponents
        return folder.starts(with: base) ? folder.dropFirst(base.count).joined(separator: "/") : ""
    }

    /// The config's own custom rule ids followed by the shared ones it does not define itself: every
    /// custom rule SwiftLint runs with this config.
    public static func allCustomRuleIds(config: SwiftLintConfigFile, sharedRuleIds: [String]) -> [String] {
        config.customRuleIds + sharedRuleIds.filter { !config.customRuleIds.contains($0) }
    }

    /// One error per way the config drops a rule of `shared`, the lint file armador ships: a missing or
    /// other `parent_config`, an `only_rules` list, a shared rule, `custom_rules` or `all` under
    /// `disabled_rules`, and a shared custom rule's key redefined under `custom_rules`.
    ///
    /// `sharedEnabledRules` are the rules SwiftLint runs with the shared file alone. They hold the rules it
    /// enables by default, which the shared file does not list and an app may not switch off either.
    public static func sharedRuleErrors(config: SwiftLintConfigFile,
                                        shared: SwiftLintConfigFile,
                                        sharedEnabledRules: Set<String>,
                                        namesSharedParent: Bool) -> [String] {
        let sharedCustomRules = Set(shared.customRuleIds)
        let sharedRules = sharedCustomRules.union(configuredOptInRules(config: shared)).union(sharedEnabledRules)
        var errors: [String] = []
        if !namesSharedParent {
            let found = config.parentConfig.map { "it names '\($0)'" } ?? "it has none"
            errors.append("parent_config is not \(sharedParent) (\(found)), so the shared rule set does not run " +
                "— set `parent_config: \(sharedParent)`")
        }
        if !config.ruleLists["only_rules", default: []].isEmpty {
            errors.append("only_rules replaces the shared rule set: SwiftLint runs the rules it lists and no other " +
                "— delete the list; exempt one line with `// swiftlint:disable:next <rule>` and the reason")
        }
        for entry in config.ruleLists["disabled_rules", default: []] {
            if entry.rule == "custom_rules" {
                errors.append("disabled_rules[\(entry.position)] 'custom_rules' switches off every shared custom rule " +
                    "(\(shared.customRuleIds.joined(separator: ", "))) — remove it")
            } else if entry.rule == "all" {
                errors.append("disabled_rules[\(entry.position)] 'all' switches off every shared rule — remove it")
            } else if sharedRules.contains(entry.rule) {
                errors.append("disabled_rules[\(entry.position)] switches off shared rule '\(entry.rule)' — remove it; " +
                    "exempt one line with `// swiftlint:disable:next \(entry.rule)` and the reason")
            }
        }
        for id in config.customRuleIds where sharedCustomRules.contains(id) {
            errors.append("custom_rules redefines shared rule '\(id)' — remove the key; the rule comes from \(sharedParent)")
        }
        return errors
    }
}
