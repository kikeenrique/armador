//
//  SourcePathPattern.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One entry of a lint file's `included:` or `excluded:`, or of a format file's `--exclude`: a file, a
/// folder with everything below it, or a glob of either.
public struct SourcePathPattern: Sendable {
    /// The entry as the app wrote it.
    public let entry: String
    private let expression: String

    /// Reads `entry`, relative to `folder` (repository-relative, empty for the root). Nil for a form
    /// that cannot be compared with a repository path: an absolute or climbing path, a variable, a
    /// bracket or brace glob.
    public init?(_ entry: String, relativeTo folder: String = "") {
        let components = (folder.split(separator: "/") + entry.split(separator: "/")).filter { $0 != "." }
        guard !entry.isEmpty, !entry.hasPrefix("/"), !entry.hasPrefix("~"), !components.contains(".."),
              !entry.contains(where: { "[]{}$\\".contains($0) }) else {
            return nil
        }
        self.entry = entry
        var expression = "^"
        for (index, component) in components.enumerated() {
            let isLast = index == components.count - 1
            if component == "**" {
                expression += isLast ? ".*" : "(?:.*/)?"
                continue
            }
            expression += NSRegularExpression.escapedPattern(for: String(component))
                .replacingOccurrences(of: "\\*", with: "[^/]*")
                .replacingOccurrences(of: "\\?", with: "[^/]")
            expression += isLast ? "" : "/"
        }
        self.expression = expression + (components.isEmpty ? "" : "(?:/.*)?$")
    }

    /// Whether the repository-relative `path` is the entry or lies below it.
    public func covers(_ path: String) -> Bool {
        path.range(of: expression, options: .regularExpression) != nil
    }
}
