//
//  SwiftLintConfigCheckTests+Differences.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

extension SwiftLintConfigCheckTests {
    @Suite("swiftlint-config-check — how an app may differ from the shared set")
    struct Differences {
        static let sharedConfig = SwiftLintConfigFile(contents: """
        opt_in_rules:
          - file_name
        line_length:
          warning: 130
          ignores_comments: true
        custom_rules:
          rule_shared:
            regex: 'x'
        """)

        /// What SwiftLint prints for the shared file alone, in the form of its `--config-only`.
        static let sharedOutput = """
        file_name:
          severity: warning
          excluded: ["main.swift"]
          excluded_paths: []
        identifier_name:
          min_length:
            warning: 2
          max_length:
            warning: 60
          excluded: ["^x$"]
        line_length:
          warning: 130
          ignores_comments: true
        sorted_imports:
          severity: warning
          grouping: names
        trailing_comma:
          severity: warning
          mandatory_comma: false
        """

        /// The report for the app's `contents`, SwiftLint having resolved `changes` of the shared output.
        static func report(_ contents: String, resolving changes: [(String, String)] = []) -> SharedSettingsReport {
            let output = changes.reduce(sharedOutput) { $0.replacingOccurrences(of: $1.0, with: $1.1) }
            return SwiftLintConfigCheck.differences(
                config: SwiftLintConfigFile(contents: contents),
                configName: ".swiftlint.yml",
                resolved: SwiftLintResolvedConfig(output: output),
                shared: SwiftLintSharedSet(config: sharedConfig,
                                           resolved: SwiftLintResolvedConfig(output: sharedOutput),
                                           enabledRules: ["file_name", "identifier_name", "line_length", "trailing_comma"]),
                knownRules: ["file_name", "identifier_name", "line_length", "sorted_imports", "trailing_comma"]
            )
        }

        @Test("SwiftLint's printed options are read by rule, a nested one under its parent's name")
        func resolvedOptions() {
            // Given/When: the printed options.
            let resolved = SwiftLintResolvedConfig(output: Self.sharedOutput)

            // Then: a nested option carries its parent, and the next plain one does not.
            #expect(resolved.options["identifier_name"] == [
                "min_length.warning": "2", "max_length.warning": "60", "excluded": "[\"^x$\"]"
            ])
        }

        @Test("an own custom rule and a further opt-in rule, configured as the app likes, are listed")
        func ownRules() {
            // Given/When: both, the opt-in rule with an option of its own.
            let report = Self.report("""
            opt_in_rules:
              - sorted_imports
              - file_name
            sorted_imports:
              grouping: attributes
            custom_rules:
              rule_own:
                regex: 'x'
            """, resolving: [("grouping: names", "grouping: attributes")])

            // Then: one line each, and nothing refused; the rule the shared file has too is no difference.
            #expect(report == SharedSettingsReport(allowed: ["own custom rule: rule_own", "own opt-in rule: sorted_imports"]))
        }

        @Test("a tighter threshold is listed with the shared value, in both directions, and so is an added one")
        func tighter() {
            // Given/When: a lower maximum, a higher minimum and an error limit the shared set lacks.
            let line = Self.report("line_length:\n  warning: 120\n", resolving: [("warning: 130", "warning: 120")])
            let name = Self.report("identifier_name:\n  min_length: 3\n", resolving: [
                ("warning: 2\n", "warning: 3\n"),
                ("    warning: 60", "    warning: 60\n    error: 80")
            ])

            // Then: each is allowed.
            #expect(line == SharedSettingsReport(allowed: ["tighter: line_length warning 120 (shared 130)"]))
            #expect(name == SharedSettingsReport(allowed: [
                "tighter: identifier_name max_length.error 80 (shared not set)",
                "tighter: identifier_name min_length.warning 3 (shared 2)"
            ]))
        }

        @Test("a looser threshold is refused with the shared value, in both directions, and so is a dropped one")
        func looser() {
            // Given/When: a higher maximum, and a lower minimum with the maximum gone.
            let line = Self.report("line_length:\n  warning: 140\n", resolving: [("warning: 130", "warning: 140")])
            let name = Self.report("identifier_name:\n  min_length: 1\n",
                                   resolving: [("warning: 2\n", "warning: 1\n"), ("  max_length:\n    warning: 60\n", "")])

            // Then: each names the file, the key and the shared value.
            #expect(line == SharedSettingsReport(refused: [
                ".swiftlint.yml: `line_length` warning is 140, looser than the shared 130 — set 130 or stricter"
            ]))
            #expect(name.allowed.isEmpty)
            #expect(name.refused.map { $0.prefix { $0 != "—" } } == [
                ".swiftlint.yml: `identifier_name` max_length.warning is not set, looser than the shared 60 ",
                ".swiftlint.yml: `identifier_name` min_length.warning is 1, looser than the shared 2 "
            ])
        }

        @Test("another option of a shared rule must keep the shared value, even beside a tighter threshold")
        func otherOption() {
            // Given/When: a tighter block that leaves out the shared exemption of comments.
            let report = Self.report("line_length:\n  warning: 120\n", resolving: [
                ("warning: 130", "warning: 120"),
                ("ignores_comments: true", "ignores_comments: false")
            ])

            // Then: the threshold is listed and the lost option refused.
            #expect(report.allowed == ["tighter: line_length warning 120 (shared 130)"])
            #expect(report.refused == [
                ".swiftlint.yml: `line_length` ignores_comments is false, the shared value is true — " +
                    "set the shared value: the app's block replaces the shared one whole"
            ])
        }

        @Test("a block that changes nothing is refused where the shared file has none, and passes where it has one")
        func unchangedBlock() {
            // Given/When: a default's own value written down, and a repeated shared threshold.
            let frozen = Self.report("trailing_comma:\n  mandatory_comma: false\n")
            let repeated = Self.report("line_length:\n  warning: 130\n  ignores_comments: true\n")

            // Then: only the first is refused, with the values in force.
            #expect(frozen == SharedSettingsReport(refused: [
                ".swiftlint.yml: `trailing_comma` sets nothing stricter than the shared set, " +
                    "which has mandatory_comma false, severity warning — remove the block"
            ]))
            #expect(repeated == SharedSettingsReport())
        }

        @Test("a rule's style set to another value is refused, a severity raised to error is stricter")
        func styleAndSeverity() {
            // Given/When: both changes to one rule.
            let report = Self.report("trailing_comma:\n  severity: error\n  mandatory_comma: true\n",
                                     resolving: [("warning\n  mandatory_comma: false", "error\n  mandatory_comma: true")])

            // Then: the style is refused, the severity listed.
            #expect(report.allowed == ["tighter: trailing_comma severity error (shared warning)"])
            #expect(report.refused.first?.contains("mandatory_comma is true, the shared value is false") == true)
        }

        @Test("a rule's excluded list may name single Swift files; a glob, a folder or a name pattern is refused")
        func excludedFiles() {
            // Given/When: a file beside the shared one, a glob and a folder, and a list of names, not files.
            let file = Self.report("file_name:\n  excluded: [main.swift, Shapes.swift]\n",
                                   resolving: [("[\"main.swift\"]", "[\"main.swift\", \"Shapes.swift\"]")])
            let wide = Self.report("file_name:\n  excluded: [main.swift, '*.swift', Shapes]\n",
                                   resolving: [("[\"main.swift\"]", "[\"main.swift\", \"*.swift\", \"Shapes\"]")])
            let names = Self.report("identifier_name:\n  excluded: [x, q]\n", resolving: [("[\"^x$\"]", "[\"^x$\", \"^q$\"]")])

            // Then: only the named file is allowed.
            #expect(file == SharedSettingsReport(allowed: ["file_name excludes Shapes.swift"]))
            #expect(wide.allowed.isEmpty && wide.refused.count == 2)
            #expect(names.allowed.isEmpty && names.refused.count == 1)
        }

        @Test("a key that is no rule, and a block of a rule neither set runs, are refused")
        func otherKeys() {
            // Given/When: a baseline, which hides findings, and a rule configured without being opted into.
            let report = Self.report("baseline: known.json\nsorted_imports:\n  grouping: names\n")

            // Then: one line each.
            #expect(report.allowed.isEmpty)
            #expect(report.refused.count == 2)
            #expect(report.refused.first?.hasPrefix(".swiftlint.yml: `baseline` is neither a rule") == true)
        }

        @Test("the allowed differences print under one heading, and no difference prints nothing")
        func lines() {
            #expect(SwiftLintConfigCheck.differenceLines([]).isEmpty)
            #expect(SwiftLintConfigCheck.differenceLines(["own custom rule: rule_own"]) == [
                "Allowed differences from the shared lint and format set:", "- own custom rule: rule_own"
            ])
        }

        @Test("the config's folder is relative to the root, whose own is empty")
        func configFolder() {
            let root = URL(fileURLWithPath: "/app")
            #expect(SwiftLintConfigCheck.folder(of: root.appendingPathComponent(".swiftlint.yml"), root: root).isEmpty)
            #expect(SwiftLintConfigCheck.folder(of: root.appendingPathComponent("Lint/a.yml"), root: root) == "Lint")
        }
    }
}
