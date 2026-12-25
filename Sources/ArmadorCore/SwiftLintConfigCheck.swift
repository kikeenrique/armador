//
//  SwiftLintConfigCheck.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The checks `swiftlint-config-check` applies, and the lines it prints.
///
/// The `--only-rule` agreement exists because `code-style-check`'s custom-rules pass over the Tuist
/// manifests must name each custom rule (`--only-rule custom_rules` selects nothing, silently), so a
/// rule added to the config alone would stop gating the manifests. The shared rules the config takes
/// from its parent run in that pass too, so the list names them beside the config's own.
public enum SwiftLintConfigCheck {
    /// The task whose `--only-rule` list must match the custom rules the config runs, its own and the
    /// shared ones.
    public static let taskPath = "mise/tasks/code-style-check"

    /// Every rule id the config may name: SwiftLint's own, the config's and the shared custom rules,
    /// and `all`.
    public static func validRules(known: [String], config: SwiftLintConfigFile, sharedRuleIds: [String] = []) -> Set<String> {
        Set(known + config.customRuleIds + sharedRuleIds + ["all"])
    }

    /// One error per listed rule SwiftLint does not know, by rule-list key then position.
    public static func unknownRuleErrors(config: SwiftLintConfigFile, validRules: Set<String>) -> [String] {
        config.ruleLists.keys.sorted().flatMap { key in
            config.ruleLists[key, default: []]
                .filter { !validRules.contains($0.rule) }
                .map { "\(key)[\($0.position)] references unknown SwiftLint rule '\($0.rule)'" }
        }
    }

    /// One error per `warning:` line SwiftLint printed while reading the config.
    public static func warningErrors(enabledOutput: String) -> [String] {
        enabledOutput.components(separatedBy: .newlines)
            .map(SwiftLintConfigYAML.trim)
            .filter { $0.hasPrefix("warning:") }
            .map { warning in
                let text = warning.replacingOccurrences(of: #"^warning:\s*"#, with: "", options: .regularExpression)
                return "SwiftLint emitted config warning: \(text)"
            }
    }

    /// The opt-in rules `config` lists and `sharedOptInRules`, the ones its parent brings, distinct and sorted.
    public static func configuredOptInRules(config: SwiftLintConfigFile, sharedOptInRules: [String] = []) -> [String] {
        Set(config.ruleLists["opt_in_rules", default: []].map(\.rule)).union(sharedOptInRules).sorted()
    }

    /// The error naming the known opt-in rules SwiftLint did not enable, or none.
    public static func dormantOptInErrors(config: SwiftLintConfigFile,
                                          sharedOptInRules: [String] = [],
                                          validRules: Set<String>,
                                          enabledRules: [String]) -> [String] {
        let enabled = Set(enabledRules)
        let dormant = configuredOptInRules(config: config, sharedOptInRules: sharedOptInRules).filter { rule in
            rule != "all" && validRules.contains(rule) && !enabled.contains(rule)
        }
        guard !dormant.isEmpty else {
            return []
        }
        return ["configured opt-in rules are not enabled by SwiftLint: \(dormant.joined(separator: ", "))"]
    }

    /// The errors when `taskText`'s `--only-rule` ids and the config's custom rule ids differ, or
    /// when the task could not be read (`nil`).
    public static func onlyRuleErrors(taskText: String?, customRuleIds: [String], configName: String) -> [String] {
        guard let taskText else {
            return ["cannot read \(taskPath) to verify its `--only-rule` list"]
        }
        var selected: Set<String> = []
        if let pattern = try? NSRegularExpression(pattern: #"--only-rule\s+([a-z0-9_]+)"#) {
            let range = NSRange(taskText.startIndex..., in: taskText)
            for match in pattern.matches(in: taskText, range: range) {
                if let captured = Range(match.range(at: 1), in: taskText) {
                    selected.insert(String(taskText[captured]))
                }
            }
        }
        let configured = Set(customRuleIds)
        let missing = configured.subtracting(selected).sorted()
        let extra = selected.subtracting(configured).sorted()
        var errors: [String] = []
        if !missing.isEmpty {
            errors.append("\(taskPath)'s wide pass does not select custom rule(s) " +
                "\(missing.joined(separator: ", ")) — add a `--only-rule <id>` line for each")
        }
        if !extra.isEmpty {
            errors.append("\(taskPath) selects `--only-rule` \(extra.joined(separator: ", ")), " +
                "which is not a custom rule in \(configName)")
        }
        return errors
    }

    /// The failure block printed on stderr: a heading naming the config, then one `- ` line per error.
    public static func failureLines(configPath: String, errors: [String]) -> [String] {
        ["SwiftLint config check failed for \(configPath):"] + errors.map { "- \($0)" }
    }

    /// The lines that list the allowed differences from the shared files, none when there is none.
    public static func differenceLines(_ allowed: [String]) -> [String] {
        allowed.isEmpty ? [] : ["Allowed differences from the shared lint and format set:"] + allowed.map { "- \($0)" }
    }

    /// The two lines a passing check prints.
    public static func passLines(configPath: String, enabledRules: Int, configuredOptInRules: Int) -> [String] {
        [
            "SwiftLint config check passed for \(configPath)",
            "Enabled rules: \(enabledRules); configured opt-in rules: \(configuredOptInRules)"
        ]
    }
}
