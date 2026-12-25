//
//  SwiftLintConfigCheckTests+SharedRules.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension SwiftLintConfigCheckTests {
    @Suite("swiftlint-config-check — the shared rules an app keeps")
    struct SharedRules {
        static let sharedConfig = SwiftLintConfigFile(contents: """
        opt_in_rules:
          - array_init
          - empty_count
        custom_rules:
          rule_shared:
            regex: 'x'
          rule_other:
            regex: 'y'
        """)
        static let shared = sharedConfig.customRuleIds
        static let root = URL(fileURLWithPath: "/app")
        static let configURL = URL(fileURLWithPath: "/app/.swiftlint.yml")

        /// The errors for `contents` read as the root config, its parent resolved as SwiftLint does.
        static func errors(_ contents: String) -> [String] {
            let config = SwiftLintConfigFile(contents: contents)
            return SwiftLintConfigCheck.sharedRuleErrors(
                config: config,
                shared: sharedConfig,
                sharedEnabledRules: ["array_init", "empty_count", "line_length"],
                namesSharedParent: SwiftLintConfigCheck.namesSharedParent(parentConfig: config.parentConfig,
                                                                          configURL: configURL,
                                                                          root: root)
            )
        }

        @Test("a config naming the shared parent, with its own rules beside the shared ones, passes")
        func compliant() {
            // Given/When: the parent named (quoted, with ./), an own custom rule, an own opt-in rule and one the
            // shared file also lists, and a disabled rule the shared set does not run.
            let errors = Self.errors("""
            parent_config: './.armador/swiftlint.yml' # the shared rules
            disabled_rules:
              - todo
            opt_in_rules:
              - sorted_imports
              - empty_count
            custom_rules:
              rule_own:
                regex: 'x'
            """)

            // Then: nothing is reported.
            #expect(errors.isEmpty)
        }

        @Test("a missing or other parent_config is one error naming what it found and the fix")
        func parent() {
            // Given/When: a config with no parent, and one naming another file.
            let missing = Self.errors("line_length: 130\n")
            let other = Self.errors("parent_config: lint/base.yml\n")

            // Then: each says what it found and what to set.
            #expect(missing == ["parent_config is not .armador/swiftlint.yml (it has none), so the shared rule set " +
                    "does not run — set `parent_config: .armador/swiftlint.yml`"])
            #expect(other.first?.contains("(it names 'lint/base.yml')") == true)
        }

        @Test("the parent is resolved from the config's own folder, as SwiftLint resolves it")
        func parentRelativeToConfig() {
            // Given: a config one folder down that climbs to the root's file, and one that does not climb.
            let nested = URL(fileURLWithPath: "/app/Lint/.swiftlint.yml")

            // When/Then: only the path that lands on the root's .armador file names the shared parent.
            #expect(SwiftLintConfigCheck.namesSharedParent(parentConfig: "../.armador/swiftlint.yml",
                                                           configURL: nested,
                                                           root: Self.root))
            #expect(!SwiftLintConfigCheck.namesSharedParent(parentConfig: ".armador/swiftlint.yml",
                                                            configURL: nested,
                                                            root: Self.root))
            #expect(!SwiftLintConfigCheck.namesSharedParent(parentConfig: nil, configURL: Self.configURL, root: Self.root))
        }

        @Test("a shared custom rule or custom_rules under disabled_rules is an error each; another rule is not")
        func disabled() {
            // Given/When: three disabled entries, two of which switch shared custom rules off.
            let errors = Self.errors("""
            parent_config: .armador/swiftlint.yml
            disabled_rules:
              - todo
              - rule_other
              - custom_rules
            """)

            // Then: one line per entry, naming its position, the rule and the fix.
            #expect(errors == [
                "disabled_rules[2] switches off shared rule 'rule_other' — remove it; " +
                    "exempt one line with `// swiftlint:disable:next rule_other` and the reason",
                "disabled_rules[3] 'custom_rules' switches off every shared custom rule (rule_shared, rule_other) — remove it"
            ])
        }

        @Test("a rule the shared set runs is an error under disabled_rules, whether it is opted into or a default")
        func disabledEnabled() {
            // Given/When: a default rule and a shared opt-in rule disabled, the second also listed as opt-in,
            // which SwiftLint leaves off, and `all`.
            let errors = Self.errors("""
            parent_config: .armador/swiftlint.yml
            opt_in_rules:
              - array_init
            disabled_rules:
              - line_length
              - array_init
              - all
            """)

            // Then: each is named, with its position and the fix.
            #expect(errors == [
                "disabled_rules[1] switches off shared rule 'line_length' — remove it; " +
                    "exempt one line with `// swiftlint:disable:next line_length` and the reason",
                "disabled_rules[2] switches off shared rule 'array_init' — remove it; " +
                    "exempt one line with `// swiftlint:disable:next array_init` and the reason",
                "disabled_rules[3] 'all' switches off every shared rule — remove it"
            ])
        }

        @Test("a shared rule's key redefined under the config's own custom_rules is an error")
        func redefined() {
            // Given/When: the config defines a shared rule's key beside its own.
            let errors = Self.errors("""
            parent_config: .armador/swiftlint.yml
            custom_rules:
              rule_own:
                regex: 'x'
              rule_shared:
                regex: 'nothing'
            """)

            // Then: the redefinition is named, the own rule is not.
            #expect(errors == [
                "custom_rules redefines shared rule 'rule_shared' — remove the key; the rule comes from .armador/swiftlint.yml"
            ])
        }

        @Test("an only_rules list is one error, even when it names every shared custom rule")
        func onlyRules() {
            // Given/When: an allow-list of exactly the shared custom rules.
            let errors = Self.errors("""
            parent_config: .armador/swiftlint.yml
            only_rules:
              - rule_shared
              - rule_other
            """)

            // Then: one line says that the list replaces the shared set, and to delete it.
            #expect(errors == [
                "only_rules replaces the shared rule set: SwiftLint runs the rules it lists and no other — delete the list; " +
                    "exempt one line with `// swiftlint:disable:next <rule>` and the reason"
            ])
        }

        @Test("the opt-in rules counted and checked for being enabled are the config's own and the shared ones")
        func sharedOptInRules() {
            // Given: a config with an own opt-in rule and one the shared file also lists.
            let config = SwiftLintConfigFile(contents: "opt_in_rules:\n  - sorted_imports\n  - empty_count\n")
            let sharedOptIns = SwiftLintConfigCheck.configuredOptInRules(config: Self.sharedConfig)

            // When: SwiftLint enabled every one but a shared rule.
            let errors = SwiftLintConfigCheck.dormantOptInErrors(config: config,
                                                                 sharedOptInRules: sharedOptIns,
                                                                 validRules: ["array_init", "empty_count", "sorted_imports"],
                                                                 enabledRules: ["empty_count", "sorted_imports"])

            // Then: each rule is counted once, and the shared one left off is named.
            #expect(SwiftLintConfigCheck.configuredOptInRules(config: config, sharedOptInRules: sharedOptIns)
                == ["array_init", "empty_count", "sorted_imports"])
            #expect(errors == ["configured opt-in rules are not enabled by SwiftLint: array_init"])
        }

        @Test("the custom rules the config runs are its own then the shared ones, each once")
        func allCustomRules() {
            // Given: a config defining its own rule and redefining a shared one.
            let config = SwiftLintConfigFile(contents: """
            custom_rules:
              rule_own:
                regex: 'x'
              rule_other:
                regex: 'y'
            """)

            // When/Then: the list the task's --only-rule pass must equal, and the valid rule set.
            #expect(SwiftLintConfigCheck.allCustomRuleIds(config: config, sharedRuleIds: Self.shared)
                == ["rule_own", "rule_other", "rule_shared"])
            #expect(SwiftLintConfigCheck.validRules(known: [], config: config, sharedRuleIds: Self.shared)
                == ["rule_own", "rule_other", "rule_shared", "all"])
        }

        @Test("the task's --only-rule list must name the shared rules beside the config's own")
        func onlyRuleAgreementCountsShared() {
            // Given: a config with its own rule, and a task that names only that one.
            let config = SwiftLintConfigFile(contents: "custom_rules:\n  rule_own:\n    regex: 'x'\n")
            let ids = SwiftLintConfigCheck.allCustomRuleIds(config: config, sharedRuleIds: Self.shared)

            // When: the agreement is checked against the own-only task and the full one.
            let ownOnly = SwiftLintConfigCheck.onlyRuleErrors(taskText: "--only-rule rule_own",
                                                              customRuleIds: ids,
                                                              configName: ".swiftlint.yml")
            let full = SwiftLintConfigCheck.onlyRuleErrors(
                taskText: "--only-rule rule_shared --only-rule rule_other --only-rule rule_own",
                customRuleIds: ids,
                configName: ".swiftlint.yml"
            )

            // Then: the own-only task misses the shared rules; the full one passes.
            #expect(ownOnly == [
                "mise/tasks/code-style-check's wide pass does not select custom rule(s) rule_other, rule_shared — " +
                    "add a `--only-rule <id>` line for each"
            ])
            #expect(full.isEmpty)
        }
    }
}
