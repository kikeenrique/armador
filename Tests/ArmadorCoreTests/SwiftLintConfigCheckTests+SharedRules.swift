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
        static let shared = ["rule_shared", "rule_other"]
        static let root = URL(fileURLWithPath: "/app")
        static let configURL = URL(fileURLWithPath: "/app/.swiftlint.yml")

        /// The errors for `contents` read as the root config, its parent resolved as SwiftLint does.
        static func errors(_ contents: String) -> [String] {
            let config = SwiftLintConfigFile(contents: contents)
            return SwiftLintConfigCheck.sharedRuleErrors(
                config: config,
                sharedRuleIds: shared,
                namesSharedParent: SwiftLintConfigCheck.namesSharedParent(parentConfig: config.parentConfig,
                                                                          configURL: configURL,
                                                                          root: root)
            )
        }

        @Test("a config naming the shared parent, with its own rules beside the shared ones, passes")
        func compliant() {
            // Given/When: the parent named (quoted, with ./), an own rule, an unrelated disabled rule, and an
            // only_rules list that keeps both shared rules.
            let errors = Self.errors("""
            parent_config: './.armador/swiftlint.yml' # the shared rules
            disabled_rules:
              - todo
            only_rules:
              - rule_shared
              - rule_other
              - rule_own
            custom_rules:
              rule_own:
                regex: 'x'
            """)

            // Then: nothing is reported.
            #expect(errors.isEmpty)
        }

        @Test("a missing or other parent_config is one error naming the shared rules and the fix")
        func parent() {
            // Given/When: a config with no parent, and one naming another file.
            let missing = Self.errors("line_length: 130\n")
            let other = Self.errors("parent_config: lint/base.yml\n")

            // Then: each says what it found and what to set.
            #expect(missing == ["parent_config is not .armador/swiftlint.yml (it has none), so the shared rules " +
                    "rule_shared, rule_other do not run — set `parent_config: .armador/swiftlint.yml`"])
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

        @Test("a shared rule or custom_rules under disabled_rules is an error each; another rule is not")
        func disabled() {
            // Given/When: three disabled entries, two of which switch shared rules off.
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
                "disabled_rules[3] 'custom_rules' switches off every shared rule (rule_shared, rule_other) — remove it"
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

        @Test("an only_rules list that leaves a shared rule out names each missing one; custom_rules there does not count")
        func onlyRules() {
            // Given/When: an allow-list with one shared rule and the custom_rules group.
            let errors = Self.errors("""
            parent_config: .armador/swiftlint.yml
            only_rules:
              - line_length
              - custom_rules
              - rule_shared
            """)

            // Then: the shared rule left out is named with the fix.
            #expect(errors == [
                "only_rules leaves out shared rule 'rule_other' — add `- rule_other` to it " +
                    "(`custom_rules` there does not enable a parent's rules)"
            ])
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
