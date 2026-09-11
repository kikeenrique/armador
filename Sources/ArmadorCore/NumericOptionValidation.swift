//
//  NumericOptionValidation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The one rule every numeric `armador test` option follows: a NEGATIVE value is a typo, and a typo
//  fails the invocation (2026-09-10, review finding 9.5).
//
//  The three bounds disagreed before this. `InactivityWatchdogPlan.seconds(_:default:)` answered a
//  negative by taking its constant, with the argument written beside it — "a typo must not be the reason
//  a hang went unbounded". `--max-workers=-1` did the opposite: it dropped the memory-aware cap
//  entirely, so the bound that exists because four simulator clones OOM-killed the 8 GB Codemagic runner
//  disappeared on a typo. `--default-allowance=-5 --max-allowance=-5` clamped both to `0`, which is
//  `-test-timeouts-enabled NO` — the shape of the 2026-07-07 CI outage, reachable by two typos.
//
//  So the rule is now uniform and loud rather than uniform and silent: a negative is refused before the
//  run starts, and `0` keeps the documented meaning each option gives it (auto-size, or deliberately
//  off). Only the `--flag=-1` spelling ever reached this check; `--flag -1` fails inside ArgumentParser
//  as a missing value.
//
//  Pure and unit-testable — the CLI half is one `validate()` that throws `ValidationError` with the
//  message below.
//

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
    ///
    /// Order matters only for which message a person sees first, so it is the order the options are
    /// declared in `--help`.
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
