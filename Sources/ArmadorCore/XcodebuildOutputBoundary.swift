//
//  XcodebuildOutputBoundary.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The guard that keeps xcsift reading xcodebuild's output and nothing else. Under `--xcodebuild via-tuist`
//  Tuist runs with `--verbose` (so xcodebuild's lines reach xcsift raw), and `--verbose` also prints Tuist's
//  own debug lines on the same stream once xcodebuild has exited — HTTP requests and responses, presigned
//  URLs, the HEAD commit message verbatim, and on a failure a reprint of xcodebuild's tail. A commit
//  message line shaped like `File.swift:12:3: warning: …` would read as a diagnostic, and with `-W` turn a
//  green build red. xcodebuild ends its own output with one terminal marker line (`** BUILD SUCCEEDED **`,
//  `** TEST FAILED **`, …), so the boundary is that line: it and everything before it pass, nothing after.
//  A run with no marker at all (killed, crashed) passes whole, so a failure is never hidden.
//
//  Used by `armador build|run|shot` as a streaming filter between the producer and xcsift
//  (`Shell.pipe(…lineFilter:)`), and by `armador test` on its two xcsift passes over the raw log, whose
//  saved copy stays whole (`specs/build-and-commands.md` § *The xcodebuild route*).
//

import Foundation
import ReleaseCore

/// Admits every line up to and including xcodebuild's first terminal marker, then none.
public struct XcodebuildOutputBoundary: ShellLineFilter, Equatable {
    /// The last word of a terminal marker: how xcodebuild's action ended.
    static let outcomes: Set<Substring> = ["SUCCEEDED", "FAILED", "INTERRUPTED"]

    /// Whether the marker has gone by, so every later line is refused.
    public private(set) var isPastMarker = false

    public init() {
    }

    /// Whether `line` is one of xcodebuild's terminal markers: `** <ACTION WORDS> <OUTCOME> **`, the action
    /// in capitals (`BUILD`, `TEST`, `TEST EXECUTE`, `TEST BUILD`, `ARCHIVE`, …) and the outcome one of
    /// ``outcomes``, surrounding whitespace ignored. Anything else on the line — a prefix, a path, a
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

    /// The pure form of the guard over a whole output: the lines a fresh boundary admits, in order.
    public static func bounded(_ lines: [String]) -> [String] {
        var boundary = XcodebuildOutputBoundary()
        return lines.filter { boundary.admits($0) }
    }

    /// Passes `line` while the marker has not gone by; the marker itself passes and closes the boundary.
    public mutating func admits(_ line: String) -> Bool {
        guard !isPastMarker else {
            return false
        }
        isPastMarker = Self.isTerminalMarker(line)
        return true
    }
}
