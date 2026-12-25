//
//  SwiftLintConfigCheckTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

/// `swiftlint-config-check`: reading the config, SwiftLint's rule tables, and each check, passing and failing.
enum SwiftLintConfigCheckTests {
    @Suite("swiftlint-config-check — reading the config")
    struct Reading {
        @Test("a well-formed config yields its rule lists with positions and its custom rule ids, and no error")
        func wellFormed() {
            // Given: opt-in rules (one quoted, one commented), a disabled rule, and two custom rules.
            let config = SwiftLintConfigFile(contents: """
            # comment
            opt_in_rules:
              - empty_count
              - 'first_where' # trailing comment
            disabled_rules:
              - todo
            line_length:
              warning: 130
            custom_rules:
              rule_a:
                regex: 'x'
              rule_b:
                regex: 'y'
            """)

            // When/Then: entries keep their 1-based positions, quotes and comments are stripped.
            #expect(config.errors.isEmpty)
            #expect(config.ruleLists["opt_in_rules"] == [
                SwiftLintConfigRuleEntry(rule: "empty_count", position: 1),
                SwiftLintConfigRuleEntry(rule: "first_where", position: 2)
            ])
            #expect(config.ruleLists["disabled_rules"] == [SwiftLintConfigRuleEntry(rule: "todo", position: 1)])
            #expect(config.ruleLists["only_rules"]?.isEmpty == true)
            #expect(config.customRuleIds == ["rule_a", "rule_b"])
        }

        @Test("each structural problem is an error, in the order found")
        func structuralErrors() {
            // Given: an empty entry, a mapping entry, a boolean entry, an inline list and a bare word.
            let config = SwiftLintConfigFile(contents: """
            opt_in_rules:
              -
              - key: value
            only_rules:
              - true
            disabled_rules: [todo]
            custom_rules: {}
            not-a-key
            """)

            // When/Then: one error each, naming the list and the 1-based position.
            #expect(config.errors == [
                "opt_in_rules[1] must not be empty",
                "opt_in_rules[2] must be a rule identifier string, got 'key: value'",
                "only_rules[1] must be a rule identifier string, got 'true'",
                "disabled_rules must be a YAML list of rule identifier strings",
                "custom_rules must be a YAML dictionary when present",
                "top-level YAML entries must be dictionaries; got 'not-a-key'"
            ])
        }

        @Test("the paths, the top-level keys and quoted or deeper-indented ids are read")
        func pathsAndKeys() {
            // Given: a path list per line and one in brackets, a quoted key, and custom rules indented by four.
            let config = SwiftLintConfigFile(contents: """
            included: [Modules, "Other Tools"] # both
            'excluded':
            - Modules/Vendor
              # a note
            - "**/Generated"
            custom_rules:
                rule_a:
                    regex: 'x'
                'rule_b':
                    regex: 'y'
            """)

            // When/Then: every form gives the same plain values.
            #expect(config.errors.isEmpty)
            #expect(config.pathLists == ["included": ["Modules", "Other Tools"], "excluded": ["Modules/Vendor", "**/Generated"]])
            #expect(config.topLevelKeys == ["included", "excluded", "custom_rules"])
            #expect(config.customRuleIds == ["rule_a", "rule_b"])
        }

        @Test("a path list this reader cannot follow is an error, never an empty list",
              arguments: [
                  "excluded: [Modules,\n  Other]\n",
                  "excluded: *paths\n",
                  "excluded:\n  - *path\n",
                  "excluded:\n  key: x\n"
              ])
        func unreadablePaths(contents: String) {
            // Given/When/Then: a list over two lines, an alias, an aliased entry and a mapping.
            #expect(SwiftLintConfigFile(contents: contents).errors.first?.hasPrefix("excluded must be a list of paths") == true)
        }

        @Test("a config with no top-level key is not a mapping")
        func notAMapping() {
            // Given/When/Then: only comments.
            #expect(SwiftLintConfigFile(contents: "# nothing\n").errors == ["root YAML value must be a dictionary"])
        }

        @Test("the rule table's identifier column is read once each, header and non-identifiers skipped")
        func ruleTable() {
            // Given: a table excerpt with a header, a repeated row and a junk row.
            let output = """
            +------------+--------+
            | identifier | opt-in |
            | empty_count | yes |
            | todo | no |
            | empty_count | yes |
            | Not-An-Id | no |
            """

            // When/Then: the two identifiers, in order.
            #expect(SwiftLintRuleTable.identifiers(in: output) == ["empty_count", "todo"])
        }
    }

    @Suite("swiftlint-config-check — the checks")
    struct Checks {
        static let config = SwiftLintConfigFile(contents: """
        opt_in_rules:
          - empty_count
          - first_where
          - all
        disabled_rules:
          - no_such_rule
        custom_rules:
          rule_a:
            regex: 'x'
        """)

        @Test("a listed rule SwiftLint does not know is an error; known, custom and `all` pass")
        func unknownRules() {
            // Given: SwiftLint knows the two opt-in rules only.
            let valid = SwiftLintConfigCheck.validRules(known: ["empty_count", "first_where"], config: Self.config)

            // When/Then: only the unknown disabled rule is reported, with its key and position.
            #expect(valid.contains("rule_a") && valid.contains("all"))
            #expect(SwiftLintConfigCheck.unknownRuleErrors(config: Self.config, validRules: valid) == [
                "disabled_rules[1] references unknown SwiftLint rule 'no_such_rule'"
            ])
        }

        @Test("every warning: line SwiftLint printed is an error; other lines are not")
        func warnings() {
            // Given/When: an enabled-rules run that warned once.
            let errors = SwiftLintConfigCheck.warningErrors(enabledOutput: "| empty_count |\n  warning: 'x' is not valid\n")

            // Then: the warning without its prefix; a clean run gives none.
            #expect(errors == ["SwiftLint emitted config warning: 'x' is not valid"])
            #expect(SwiftLintConfigCheck.warningErrors(enabledOutput: "| empty_count |\n").isEmpty)
        }

        @Test("a known opt-in rule SwiftLint did not enable is dormant; enabled ones and `all` are not")
        func dormant() {
            // Given: the valid set, with first_where missing from the enabled table.
            let valid: Set = ["empty_count", "first_where", "all"]

            // When: one run enabled only empty_count, another both.
            let partly = SwiftLintConfigCheck.dormantOptInErrors(config: Self.config,
                                                                 validRules: valid,
                                                                 enabledRules: ["empty_count"])
            let fully = SwiftLintConfigCheck.dormantOptInErrors(config: Self.config,
                                                                validRules: valid,
                                                                enabledRules: ["empty_count", "first_where"])

            // Then: first_where is named; with both enabled nothing is.
            #expect(partly == ["configured opt-in rules are not enabled by SwiftLint: first_where"])
            #expect(fully.isEmpty)
            #expect(SwiftLintConfigCheck.configuredOptInRules(config: Self.config) == ["all", "empty_count", "first_where"])
        }

        @Test("the task's --only-rule list must equal the custom rule ids")
        func onlyRules() {
            // Given: a task selecting rule_a, one selecting rule_b, and an unreadable task.
            let name = ".swiftlint.yml"
            let matching = SwiftLintConfigCheck.onlyRuleErrors(taskText: "  --only-rule rule_a \\\n",
                                                               customRuleIds: ["rule_a"],
                                                               configName: name)
            let drifted = SwiftLintConfigCheck.onlyRuleErrors(taskText: "--only-rule rule_b",
                                                              customRuleIds: ["rule_a"],
                                                              configName: name)
            let unreadable = SwiftLintConfigCheck.onlyRuleErrors(taskText: nil, customRuleIds: [], configName: name)

            // When/Then: agreement passes; drift names the missing and the extra rule; no task is an error.
            #expect(matching.isEmpty)
            #expect(drifted == [
                "mise/tasks/code-style-check's wide pass does not select custom rule(s) rule_a — " +
                    "add a `--only-rule <id>` line for each",
                "mise/tasks/code-style-check selects `--only-rule` rule_b, which is not a custom rule in .swiftlint.yml"
            ])
            #expect(unreadable == ["cannot read mise/tasks/code-style-check to verify its `--only-rule` list"])
        }

        @Test("the failure block and the pass lines read as before")
        func output() {
            // Given/When: a failure with two errors and a pass.
            let failure = SwiftLintConfigCheck.failureLines(configPath: "/r/.swiftlint.yml", errors: ["a", "b"])
            let pass = SwiftLintConfigCheck.passLines(
                configPath: "/r/.swiftlint.yml",
                enabledRules: 169,
                configuredOptInRules: 75
            )

            // Then: the heading with one dash line per error; the two pass lines.
            #expect(failure == ["SwiftLint config check failed for /r/.swiftlint.yml:", "- a", "- b"])
            #expect(pass == [
                "SwiftLint config check passed for /r/.swiftlint.yml",
                "Enabled rules: 169; configured opt-in rules: 75"
            ])
        }
    }
}
