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
/// SwiftLint merges a parent's custom rules into the child, but lets the child drop one without a
/// word: by listing it (or `custom_rules`) under `disabled_rules`, by redefining its key under its own
/// `custom_rules`, or by an `only_rules` list that leaves it out. Naming `custom_rules` in
/// `only_rules` does not enable a parent's rules, so each shared rule must be listed by its id there.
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

    /// The config's own custom rule ids followed by the shared ones it does not define itself: every
    /// custom rule SwiftLint runs with this config.
    public static func allCustomRuleIds(config: SwiftLintConfigFile, sharedRuleIds: [String]) -> [String] {
        config.customRuleIds + sharedRuleIds.filter { !config.customRuleIds.contains($0) }
    }

    /// One error per way the config drops a shared rule: a missing or other `parent_config`, a shared
    /// rule or `custom_rules` under `disabled_rules`, a shared rule's key redefined under
    /// `custom_rules`, and an `only_rules` list that leaves a shared rule out.
    public static func sharedRuleErrors(config: SwiftLintConfigFile,
                                        sharedRuleIds: [String],
                                        namesSharedParent: Bool) -> [String] {
        let shared = Set(sharedRuleIds)
        var errors: [String] = []
        if !namesSharedParent {
            let found = config.parentConfig.map { "it names '\($0)'" } ?? "it has none"
            errors.append("parent_config is not \(sharedParent) (\(found)), so the shared rules " +
                "\(sharedRuleIds.joined(separator: ", ")) do not run — set `parent_config: \(sharedParent)`")
        }
        for entry in config.ruleLists["disabled_rules", default: []] {
            if entry.rule == "custom_rules" {
                errors.append("disabled_rules[\(entry.position)] 'custom_rules' switches off every shared rule " +
                    "(\(sharedRuleIds.joined(separator: ", "))) — remove it")
            } else if shared.contains(entry.rule) {
                errors.append("disabled_rules[\(entry.position)] switches off shared rule '\(entry.rule)' — remove it; " +
                    "exempt one line with `// swiftlint:disable:next \(entry.rule)` and the reason")
            }
        }
        for id in config.customRuleIds where shared.contains(id) {
            errors.append("custom_rules redefines shared rule '\(id)' — remove the key; the rule comes from \(sharedParent)")
        }
        let only = Set(config.ruleLists["only_rules", default: []].map(\.rule))
        if !only.isEmpty {
            for id in sharedRuleIds where !only.contains(id) {
                errors.append("only_rules leaves out shared rule '\(id)' — add `- \(id)` to it " +
                    "(`custom_rules` there does not enable a parent's rules)")
            }
        }
        return errors
    }
}
