//
//  TestPartLinePrefix.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Prefixes every line one run of `armador test-parts` prints with `[<label>] `, so the console of
/// several runs at once says which run each line is from. Every line is admitted; a blank line gets
/// the prefix too, and a line that is not valid UTF-8 passes unprefixed (`ShellLineFilter`). The
/// run's own `build/xcodebuild-<label>.log` is written by the child and stays unprefixed.
///
/// A line that starts with `::` stays as it is: it is a GitHub workflow command (`::warning`, `::error`),
/// which GitHub reads only at the start of its line.
public struct TestPartLinePrefix: ShellLineFilter {
    /// `[<label>] `.
    public let prefix: String

    /// The prefix for the part labelled `label`.
    public init(label: String) {
        prefix = "[\(label)] "
    }

    /// Every line is passed on.
    public func admits(_: String) -> Bool {
        true
    }

    /// The line with the part's prefix, or unchanged when it is a workflow command.
    public func replacement(for line: String) -> String? {
        line.hasPrefix("::") ? line : prefix + line
    }
}
