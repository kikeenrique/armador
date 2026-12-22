//
//  XcodebuildOutputBoundary.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Admits every line up to and including xcodebuild's first terminal marker, then none, or on a test run
/// only xcodebuild's own test-result lines.
///
/// It keeps xcsift reading xcodebuild's output only: under `via-tuist`, Tuist's `--verbose` debug
/// lines follow the marker, and a commit message shaped like a diagnostic would fail a green build under
/// `-W`. A parallel test run on simulator clones prints its tests' results after the marker too, so the
/// caller says which lines may follow it (``AfterMarker``). Output with no marker (a killed run) passes
/// whole, so a failure is never hidden.
/// `specs/build-and-commands.md` § The xcodebuild route: `--xcodebuild direct|via-tuist`; ADR-0005.
public struct XcodebuildOutputBoundary: ShellLineFilter, Equatable {
    /// What passes once the marker has gone by.
    public enum AfterMarker: Sendable, Equatable {
        /// No line: a build prints nothing of its own after its marker.
        case nothing
        /// The lines of the block a parallel test run prints for its clones
        /// (``XcodebuildOutputBoundary/isTestResultLine(_:)``), and no other.
        case testResults
    }

    /// The last word of a terminal marker: how xcodebuild's action ended.
    static let outcomes: Set<Substring> = ["SUCCEEDED", "FAILED", "INTERRUPTED"]

    /// Which lines pass after the marker.
    public let afterMarker: AfterMarker

    /// Whether the marker has gone by, so a later line passes only if ``afterMarker`` lets it.
    public private(set) var isPastMarker = false

    /// A boundary that has read nothing yet; by default no line passes after the marker.
    public init(afterMarker: AfterMarker = .nothing) {
        self.afterMarker = afterMarker
    }

    /// Whether `line` is one of xcodebuild's terminal markers: `** <ACTION WORDS> <OUTCOME> **`, the action
    /// in capitals (`BUILD`, `TEST`, `TEST EXECUTE`, `TEST BUILD`, `ARCHIVE`, …) and the outcome one of
    /// `outcomes`, surrounding whitespace ignored. Anything else on the line — a prefix, a path, a
    /// lower-case word — and it is not a marker.
    public static func isTerminalMarker(_ line: String) -> Bool {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.hasPrefix("** "), trimmed.hasSuffix(" **"), trimmed.count > 6 else {
            return false
        }
        let words = trimmed.dropFirst(3).dropLast(3).split(separator: " ", omittingEmptySubsequences: false)
        guard words.count >= 2, let outcome = words.last, outcomes.contains(outcome) else {
            return false
        }
        return words.allSatisfy { word in
            !word.isEmpty && word.allSatisfy { ("A" ... "Z").contains($0) }
        }
    }

    /// Whether the whole of `line` is one of the lines xcodebuild prints for a parallel run's clones:
    /// `Testing started`, `Test suite '<suite>' started on '<device>'` or
    /// `Test case '<test>' passed|failed|skipped on '<device>' (<n> seconds)`.
    ///
    /// Nothing may stand before or after it, so a compiler diagnostic, which starts with a path, and a
    /// result line quoted inside a longer one are not result lines.
    public static func isTestResultLine(_ line: String) -> Bool {
        line == "Testing started"
            || line.wholeMatch(of: /Test suite '.+' started on '.+'/) != nil
            || line.wholeMatch(of: /Test case '.+' (?:passed|failed|skipped) on '.+' \([0-9]+(?:\.[0-9]+)? seconds\)/) != nil
    }

    /// The pure form of the guard over a whole output: the lines a fresh boundary admits, in order.
    public static func bounded(_ lines: [String], afterMarker: AfterMarker = .nothing) -> [String] {
        var boundary = XcodebuildOutputBoundary(afterMarker: afterMarker)
        return lines.filter { boundary.admits($0) }
    }

    /// Passes `line` while the marker has not gone by; the marker itself passes and closes the boundary to
    /// all but what ``afterMarker`` names.
    public mutating func admits(_ line: String) -> Bool {
        guard !isPastMarker else {
            switch afterMarker {
            case .nothing:
                return false
            case .testResults:
                return Self.isTestResultLine(line)
            }
        }
        isPastMarker = Self.isTerminalMarker(line)
        return true
    }
}
