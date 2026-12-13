//
//  CodeStyleHeaders.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Runs the header check or fix over a set of paths — `armador code-style-headers` and
/// `code-style-fix`'s first step. See `specs/build-and-commands.md` § Style, docs, housekeeping.
public enum CodeStyleHeaders {
    /// The paths read when none is given — the same list `code-style-check` and `code-style-fix` use.
    public static var defaultPaths: [String] {
        CodeStyleFixInvocation.defaultPaths
    }

    /// The mode and paths in the arguments: the first `--check` / `--fix` is the mode, every other
    /// argument a path; no path means `defaults` (``defaultPaths`` unless the caller located the
    /// manifests).
    public static func parse(_ arguments: [String],
                             defaults: [String] = defaultPaths) throws(CodeStyleHeaderError)
        -> (mode: CodeStyleHeaderMode, paths: [String]) {
        guard let mode = arguments.compactMap(CodeStyleHeaderMode.init(rawValue:)).first else {
            throw .missingMode
        }
        let paths = arguments.filter { CodeStyleHeaderMode(rawValue: $0) == nil }
        return (mode, paths.isEmpty ? defaults : paths)
    }

    /// Checks or fixes every Swift file under `paths` (relative to `root`, or absolute) and returns
    /// the root-relative paths whose header differs — in `--fix` mode, after rewriting them.
    public static func run(mode: CodeStyleHeaderMode,
                           paths: [String],
                           root: URL,
                           formatter: CodeStyleHeaderFormatter,
                           fileManager: FileManager = .default) throws -> [String] {
        var mismatches: [String] = []
        for file in try swiftFiles(in: paths, root: root, fileManager: fileManager) {
            let original = try String(contentsOf: file, encoding: .utf8)
            let relative = relativePath(file, root: root)
            let formatted = formatter.formattedContents(relativePath: relative, contents: original)
            guard formatted != original else {
                continue
            }
            switch mode {
            case .check:
                mismatches.append(relative)
            case .fix:
                try formatted.write(to: file, atomically: true, encoding: .utf8)
            }
        }
        return mismatches
    }

    /// The block `--check` prints on stderr when headers differ.
    public static func failureLines(mismatches: [String]) -> [String] {
        ["Code style headers need updating:"] + mismatches.map { "  - \($0)" } +
            ["Run `mise run code-style-fix` to update them."]
    }

    /// The current year in the Gregorian calendar, for files without a dated header.
    public static func currentYear(now: Date = Date()) -> Int {
        Calendar(identifier: .gregorian).component(.year, from: now)
    }
}
