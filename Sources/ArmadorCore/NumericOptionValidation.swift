//
//  NumericOptionValidation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The rule every numeric `armador test` option follows: a negative value is a typo, and a typo fails
/// the invocation rather than silently disarming a bound (a negative worker cap would drop the
/// memory-aware cap; negative allowances would clamp to `0`, which turns test timeouts off).
///
/// `0` keeps each option's documented meaning. Only the `--flag=-1` spelling reaches this check;
/// `--flag -1` fails inside ArgumentParser as a missing value.
public enum NumericOptionValidation {
    /// The refusal message for one option, or `nil` when the value is acceptable (non-negative, or
    /// absent because the flag was not passed).
    ///
    /// - Parameters:
    ///   - flag: the option as a person types it, e.g. `--max-workers`.
    ///   - value: the parsed value, or `nil` when the flag was not passed.
    public static func negativeValueMessage(flag: String, value: Double?) -> String? {
        guard let value, value < 0 else {
            return nil
        }
        return "\(flag) must not be negative (got \(rendered(value))). "
            + "Use 0 for this option's documented off/auto-size behaviour, or omit the flag for its default."
    }

    /// The first refusal among `options`, in the order given, or `nil` when every value is acceptable.
    public static func firstNegativeValueMessage(_ options: [(flag: String, value: Double?)]) -> String? {
        for option in options {
            if let message = negativeValueMessage(flag: option.flag, value: option.value) {
                return message
            }
        }
        return nil
    }

    /// A whole number renders without a decimal point, so `--max-workers=-1` is echoed back as `-1`
    /// rather than as `-1.0`.
    private static func rendered(_ value: Double) -> String {
        value == value.rounded() && value.magnitude < 1e15 ? String(Int(value)) : String(value)
    }
}
