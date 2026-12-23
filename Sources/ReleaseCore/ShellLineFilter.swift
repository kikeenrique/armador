//
//  ShellLineFilter.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A line-by-line decision on what a consumer gets to read: `Shell.pipe(…lineFilter:)` passes each line of
//  the producer's output through one, and `Shell.run(…inputLineFilter:)` each line of its input file
//  (``ShellLineForwarding`` does the splitting). Generic on purpose — ReleaseCore knows no xcodebuild; the
//  filters armador uses are `XcodebuildOutputBoundary` and `AssetCatalogTraitSetFilter`, which admit or
//  refuse, and `PresignedURLRedactingFilter`, which admits every line and rewrites the few that carry a
//  secret (all ArmadorCore).
//

/// Decides, line by line and in order, which lines reach a consumer, and may forward an admitted line's
/// text rewritten. A value type: each pipe or read starts from its own copy, so a filter's state belongs to
/// one stream only.
public protocol ShellLineFilter: Sendable {
    /// Whether `line` — its text without the line terminator — is passed on. Called once per line, in
    /// stream order, so a filter may change its answer for every later line.
    mutating func admits(_ line: String) -> Bool

    /// The text to forward in place of an admitted `line` (its text without the terminator; the line's own
    /// terminator is kept), or `nil` to forward the line's bytes unchanged. Asked only for an admitted line
    /// that is valid UTF-8. The default, in `ShellLineFilter+Replacement.swift`, is `nil`: a filter that
    /// only admits or refuses forwards every admitted line byte for byte.
    func replacement(for line: String) -> String?
}
