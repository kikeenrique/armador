//
//  PlatformConditionError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why a compilation condition could not be evaluated (``PlatformCondition``).
public enum PlatformConditionError: Error, Equatable, CustomStringConvertible {
    /// The condition is not well-formed.
    case unreadable(String)
    /// The condition names something the evaluator does not know.
    case unknown(String, condition: String)

    /// One line naming the condition.
    public var description: String {
        switch self {
        case let .unreadable(condition):
            "cannot read the condition `\(condition)`"
        case let .unknown(term, condition):
            "`\(term)` in `\(condition)` is not a platform condition test-matrix knows — teach PlatformCondition"
        }
    }
}
