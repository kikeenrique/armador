//
//  SwiftLintConfigCheck+Differences.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What an app's lint file changes beside the rule lists: its own rules, a rule's options and any other
/// key. An app differs from the shared set in its paths (``SourcePathCheck``), its own custom rules, a
/// stricter setting and a named file out of one rule; every other difference is refused.
extension SwiftLintConfigCheck {
    /// The top-level keys of an app's file that are not a rule's block.
    static let structuralKeys: Set = SwiftLintConfigFile.ruleListKeys
        .union(SwiftLintConfigFile.pathListKeys)
        .union(["custom_rules", "parent_config"])

    /// The differences of `config` from the `shared` set, `configName` naming the app's file in each
    /// refused line. `resolved` holds the options SwiftLint applies with the app's file, `knownRules` every
    /// rule id SwiftLint has.
    public static func differences(config: SwiftLintConfigFile,
                                   configName: String,
                                   resolved: SwiftLintResolvedConfig,
                                   shared: SwiftLintSharedSet,
                                   knownRules: Set<String>) -> SharedSettingsReport {
        let sharedEnabledRules = shared.enabledRules
        var report = SharedSettingsReport()
        report.allowed += config.customRuleIds
            .filter { !shared.config.customRuleIds.contains($0) }
            .map { "own custom rule: \($0)" }
        let ownRules = ["opt_in_rules", "analyzer_rules"]
            .flatMap { config.ruleLists[$0, default: []].map(\.rule) }
            .filter { !sharedEnabledRules.contains($0) }
        report.allowed += ownRules.map { "own opt-in rule: \($0)" }
        for key in config.topLevelKeys where !structuralKeys.contains(key) {
            guard knownRules.contains(key) else {
                report.refused.append("\(configName): `\(key)` is neither a rule nor a setting an app may have; " +
                    "the shared file does not set it — remove it")
                continue
            }
            guard sharedEnabledRules.contains(key) else {
                if !ownRules.contains(key), !ownRules.contains("all") {
                    report.refused.append("\(configName): `\(key)` is configured but runs in neither set — " +
                        "add it to opt_in_rules or remove the block")
                }
                continue
            }
            report.append(ruleDifferences(rule: key,
                                          configName: configName,
                                          sharedConfiguresRule: shared.config.topLevelKeys.contains(key),
                                          options: resolved.options[key, default: [:]],
                                          sharedOptions: shared.resolved.options[key, default: [:]]))
        }
        return report
    }

    /// The differences of one shared rule's options. A block that changes nothing passes only when the
    /// shared file has one for the rule too: elsewhere it would freeze a value the shared set leaves to
    /// SwiftLint's default.
    static func ruleDifferences(rule: String,
                                configName: String,
                                sharedConfiguresRule: Bool,
                                options: [String: String],
                                sharedOptions: [String: String]) -> SharedSettingsReport {
        var report = SharedSettingsReport()
        for option in Set(options.keys).union(sharedOptions.keys).sorted()
            where options[option] != sharedOptions[option] {
            report.append(optionDifference(rule: rule,
                                           option: option,
                                           configName: configName,
                                           value: options[option],
                                           sharedValue: sharedOptions[option]))
        }
        if report == SharedSettingsReport(), !sharedConfiguresRule {
            let values = sharedOptions.sorted { $0.key < $1.key }.map { "\($0.key) \($0.value)" }.joined(separator: ", ")
            report.refused.append("\(configName): `\(rule)` sets nothing stricter than the shared set, " +
                "which has \(values) — remove the block")
        }
        return report
    }

    private static func optionDifference(rule: String,
                                         option: String,
                                         configName: String,
                                         value: String?,
                                         sharedValue: String?) -> SharedSettingsReport {
        let found = value ?? "not set"
        let expected = sharedValue ?? "not set"
        let kind = SwiftLintOptionKind.of(rule: rule, option: option)
        if kind == .fileNames {
            return fileNameDifference(rule: rule,
                                      configName: configName,
                                      list: value ?? "[]",
                                      sharedList: sharedValue ?? "[]")
        }
        if let kind, let strictness = kind.strictness(value), let shared = kind.strictness(sharedValue) {
            if strictness == shared {
                return SharedSettingsReport()
            }
            if strictness > shared {
                return SharedSettingsReport(allowed: ["tighter: \(rule) \(option) \(found) (shared \(expected))"])
            }
            return SharedSettingsReport(refused: [
                "\(configName): `\(rule)` \(option) is \(found), looser than the shared \(expected) — " +
                    "set \(expected) or stricter"
            ])
        }
        return SharedSettingsReport(refused: [
            "\(configName): `\(rule)` \(option) is \(found), the shared value is \(expected) — " +
                "set the shared value: the app's block replaces the shared one whole"
        ])
    }

    /// The files an app's `excluded` list adds to a rule's own, each one Swift file by name.
    private static func fileNameDifference(rule: String,
                                           configName: String,
                                           list: String,
                                           sharedList: String) -> SharedSettingsReport {
        guard SwiftLintConfigYAML.isFlowList(list) else {
            return SharedSettingsReport(refused: [
                "\(configName): `\(rule)` excluded \(list) cannot be read; the shared value is \(sharedList) — " +
                    "list single file names"
            ])
        }
        let names = SwiftLintConfigYAML.flowList(list)
        let sharedNames = SwiftLintConfigYAML.flowList(sharedList)
        var report = SharedSettingsReport()
        for name in names where !sharedNames.contains(name) {
            if name.hasSuffix(".swift"), !name.contains(where: { "*?[]{}^$\\|+(".contains($0) }) {
                report.allowed.append("\(rule) excludes \(name)")
            } else {
                report.refused.append("\(configName): `\(rule)` excluded '\(name)' is not a single Swift file; the shared " +
                    "value is \(sharedList) — name each file")
            }
        }
        let dropped = sharedNames.filter { !names.contains($0) }
        if !dropped.isEmpty {
            report.allowed.append("tighter: \(rule) no longer excludes \(dropped.joined(separator: ", "))")
        }
        return report
    }
}
