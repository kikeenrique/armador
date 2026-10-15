//
//  SwiftLintConfigRuleEntry.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// One rule identifier listed under a rule-list key, with its 1-based position in that list.
public struct SwiftLintConfigRuleEntry: Equatable, Sendable {
    public let rule: String
    public let position: Int

    public init(rule: String, position: Int) {
        self.rule = rule
        self.position = position
    }
}
