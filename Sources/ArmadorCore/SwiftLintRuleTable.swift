//
//  SwiftLintRuleTable.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The rule identifiers in the table `swiftlint rules` prints (`| identifier | opt-in | … |`).
public enum SwiftLintRuleTable {
    /// The identifier column's values, in order, each once; the header row and any cell that is not
    /// a lowercase identifier are skipped.
    public static func identifiers(in output: String) -> [String] {
        var seen = Set<String>()
        var identifiers: [String] = []
        for line in output.components(separatedBy: .newlines) where line.hasPrefix("|") {
            let columns = line.split(separator: "|", omittingEmptySubsequences: false)
                .map { SwiftLintConfigYAML.trim(String($0)) }
            guard columns.count > 1 else {
                continue
            }
            let identifier = columns[1]
            guard identifier != "identifier", isRuleIdentifier(identifier), !seen.contains(identifier) else {
                continue
            }
            seen.insert(identifier)
            identifiers.append(identifier)
        }
        return identifiers
    }

    static func isRuleIdentifier(_ value: String) -> Bool {
        !value.isEmpty && value.allSatisfy { character in
            character == "_" || character.isLowercase || character.isNumber
        }
    }
}
