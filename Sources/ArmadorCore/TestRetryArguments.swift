//
//  TestRetryArguments.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The forwarded xcodebuild arguments that make a run repeat or retry its tests, which `armador test`
/// refuses before anything is built or booted.
///
/// The shared rules let no run retry itself: a test that passes only on a retry is a finding, and a
/// retry hides it. `check-test-plans` refuses a plan that sets a repetition mode; these are the same
/// settings typed on the command line (`xcodebuild -help`).
public enum TestRetryArguments {
    /// The flags that stand alone.
    static let flags: Set = ["-retry-tests-on-failure", "-run-tests-until-failure"]
    /// The flags that take a value: an iteration count, and whether each repetition relaunches.
    static let flagsWithValue: Set = ["-test-iterations", "-test-repetition-relaunch-enabled"]

    /// Every retry or repetition flag in `arguments`, each with its value when one follows it, in the
    /// order typed. A flag spelled with two dashes or as `-flag=value` counts too, since a typo of the
    /// form must not slip a retry through.
    public static func found(in arguments: [String]) -> [String] {
        var found: [String] = []
        var index = arguments.startIndex
        while index < arguments.endIndex {
            let argument = arguments[index]
            let name = canonicalName(of: argument)
            if flags.contains(name) {
                found.append(argument)
            } else if flagsWithValue.contains(name) {
                let next = arguments.index(after: index)
                if !argument.contains("="), next < arguments.endIndex, !arguments[next].hasPrefix("-") {
                    found.append("\(argument) \(arguments[next])")
                    index = next
                } else {
                    found.append(argument)
                }
            }
            index = arguments.index(after: index)
        }
        return found
    }

    /// Why the run must not start, or nil when `arguments` carry no retry or repetition flag.
    public static func refusal(arguments: [String]) -> String? {
        let found = found(in: arguments)
        guard !found.isEmpty else {
            return nil
        }
        return "\(found.joined(separator: ", ")) would make xcodebuild repeat or retry tests, and no run "
            + "retries itself (wow.md § Tests): a test that passes only on a retry is a finding. "
            + "Drop it; nothing was built or booted"
    }

    /// `argument` with one leading dash and no `=value`, so every spelling compares with the flag sets.
    private static func canonicalName(of argument: String) -> String {
        let name = argument.split(separator: "=", maxSplits: 1).first.map(String.init) ?? argument
        return name.hasPrefix("--") ? String(name.dropFirst()) : name
    }
}
