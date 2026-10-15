//
//  SwiftLintConfigCheck.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador swiftlint-config-check`'s verdicts, from the parsed config and SwiftLint's own two rule
//  tables (`swiftlint rules`, every rule it knows; `swiftlint rules --config <file> --enabled`, the
//  rules the config turns on). The config must name no unknown rule, make SwiftLint emit no config
//  warning, enable every opt-in rule it lists, and agree with `code-style-check`'s `--only-rule` list.
//
//  Why the last one: `mise run code-style-check` runs SwiftLint twice — the full rule set over
//  `Projects`, and a pass restricted to the custom rules over the Tuist manifests. That second pass has
//  to name each custom rule with its own `--only-rule`, because `--only-rule custom_rules` is accepted
//  but selects nothing. Nothing else ties the two lists together, so a custom rule added to the config
//  but not to the task would silently stop gating the manifests.
//

import Foundation

/// The checks `swiftlint-config-check` applies, and the lines it prints.
public enum SwiftLintConfigCheck {
    /// The task whose `--only-rule` list must match the config's `custom_rules` keys.
    public static let taskPath = "mise/tasks/code-style-check"

    /// Every rule id the config may name: SwiftLint's own, the config's custom rules, and `all`.
    public static func validRules(known: [String], config: SwiftLintConfigFile) -> Set<String> {
        Set(known + config.customRuleIds + ["all"])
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

    /// The configured opt-in rules, distinct and sorted.
    public static func configuredOptInRules(config: SwiftLintConfigFile) -> [String] {
        Array(Set(config.ruleLists["opt_in_rules", default: []].map(\.rule))).sorted()
    }

    /// The error naming the known opt-in rules SwiftLint did not enable, or none.
    public static func dormantOptInErrors(config: SwiftLintConfigFile,
                                          validRules: Set<String>,
                                          enabledRules: [String]) -> [String] {
        let enabled = Set(enabledRules)
        let dormant = configuredOptInRules(config: config).filter { rule in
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

    /// The two lines a passing check prints.
    public static func passLines(configPath: String, enabledRules: Int, configuredOptInRules: Int) -> [String] {
        [
            "SwiftLint config check passed for \(configPath)",
            "Enabled rules: \(enabledRules); configured opt-in rules: \(configuredOptInRules)"
        ]
    }
}
