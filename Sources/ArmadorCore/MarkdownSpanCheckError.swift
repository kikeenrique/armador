//
//  MarkdownSpanCheckError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `markdown-check` could not read its input — exit 2, never a finding.
public enum MarkdownSpanCheckError: Error, Equatable {
    /// A path argument that does not exist.
    case noSuchFile(String)
    /// A file that cannot be read as UTF-8.
    case unreadable(String)
    /// `git ls-files` failed or printed something unusable.
    case trackedFiles(String)

    /// The line printed for it, prefixed with the command's name.
    public var message: String {
        switch self {
        case let .noSuchFile(path):
            "markdown-check: no such file: \(path)"
        case let .unreadable(path):
            "markdown-check: cannot read \(path) as UTF-8"
        case let .trackedFiles(reason):
            "markdown-check: \(reason)"
        }
    }

    /// The exit code: 2, a usage or input error (1 is reserved for findings).
    public var exitCode: Int32 {
        2
    }
}
