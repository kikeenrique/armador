//
//  SwiftLintOptionKind.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Which options of a shared rule an app may set to another value, and which way is stricter.
///
/// The table is explicit: an option it does not name must keep the shared value.
public enum SwiftLintOptionKind: Equatable, Sendable {
    /// A number whose lower value finds more; without it, there is no limit.
    case lowerIsStricter
    /// A number whose higher value finds more; without it, the limit is zero.
    case higherIsStricter
    /// `warning` or `error`, the second being stricter.
    case severity
    /// A list of file names the rule leaves out.
    case fileNames

    /// The rules whose `warning` and `error` are a maximum.
    static let maximumRules: Set = [
        "closure_body_length", "cyclomatic_complexity", "enum_case_associated_values_count", "file_length",
        "function_body_length", "function_parameter_count", "large_tuple", "line_length", "type_body_length"
    ]

    /// The rules that hold a name between a `min_length` and a `max_length`. Their `excluded` lists
    /// names, not files, so it is not in the table.
    static let nameRules: Set = ["generic_type_name", "identifier_name", "type_name"]

    /// The kind of `option` of `rule`, nil when the app must keep the shared value.
    public static func of(rule: String, option: String) -> SwiftLintOptionKind? {
        switch (rule, option) {
        case (_, "severity"):
            .severity
        case ("file_name", "excluded"),
             ("file_name_no_space", "excluded"):
            .fileNames
        case ("nesting", "type_level.warning"),
             ("nesting", "type_level.error"),
             ("nesting", "function_level.warning"),
             ("nesting", "function_level.error"),
             ("vertical_whitespace", "max_empty_lines"),
             // A shorter literal then needs its separators too.
             ("number_separator", "minimum_length"):
            .lowerIsStricter
        case (_, "warning") where maximumRules.contains(rule),
             (_, "error") where maximumRules.contains(rule),
             (_, "max_length.warning") where nameRules.contains(rule),
             (_, "max_length.error") where nameRules.contains(rule):
            .lowerIsStricter
        case (_, "min_length.warning") where nameRules.contains(rule),
             (_, "min_length.error") where nameRules.contains(rule):
            .higherIsStricter
        default:
            nil
        }
    }

    /// How much `value` finds, as a number that grows with strictness; nil when it cannot be read.
    func strictness(_ value: String?) -> Double? {
        switch self {
        case .lowerIsStricter:
            guard let value else {
                return -Double.infinity
            }
            return Double(value).map { -$0 }
        case .higherIsStricter:
            guard let value else {
                return 0
            }
            return Double(value)
        case .severity:
            return value.flatMap { ["warning": 0, "error": 1][$0] }
        case .fileNames:
            return nil
        }
    }
}
