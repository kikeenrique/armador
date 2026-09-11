//
//  CodeSplit.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One bucket's two numbers — how many files, how many lines — and the fold that turns a list of
//  `(path, lines)` pairs into one ``CodeSplit`` per ``SwiftFileCategory``.
//
//  Pure on purpose: the caller does the I/O (`git ls-files`, then ``LineCounter``) and hands the
//  result here, so the arithmetic that the doc's columns rest on is unit-testable without a repo.
//

import Foundation

/// A file count and a line count for one bucket of the codebase.
public struct CodeSplit: Codable, Equatable, Sendable {
    /// The identity of the fold — the value a bucket with no files reports.
    public static let empty = CodeSplit(files: 0, lines: 0)

    public let files: Int
    public let lines: Int

    public init(files: Int, lines: Int) {
        self.files = files
        self.lines = lines
    }

    /// Bucket every entry by ``SwiftFileCategory/classify(path:)`` and total it.
    ///
    /// Every category is present in the result, `.empty` when nothing landed in it, so a caller never
    /// has to decide whether a missing key means zero or means "not measured".
    public static func aggregate(_ entries: [(path: String, lines: Int)]) -> [SwiftFileCategory: CodeSplit] {
        var totals: [SwiftFileCategory: CodeSplit] = [:]
        for category in SwiftFileCategory.allCases {
            totals[category] = .empty
        }
        for entry in entries {
            let category = SwiftFileCategory.classify(path: entry.path)
            let running = totals[category] ?? .empty
            totals[category] = CodeSplit(files: running.files + 1, lines: running.lines + entry.lines)
        }
        return totals
    }
}
