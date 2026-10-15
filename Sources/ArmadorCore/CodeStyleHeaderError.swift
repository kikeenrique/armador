//
//  CodeStyleHeaderError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// Why `code-style-headers` could not run — exit 1, like a mismatch.
public enum CodeStyleHeaderError: Error, Equatable {
    /// A path argument that does not exist.
    case missingPath(String)
    /// Neither `--check` nor `--fix` was given.
    case missingMode

    /// The line printed on stderr.
    public var message: String {
        switch self {
        case let .missingPath(path):
            "Path does not exist: \(path)"
        case .missingMode:
            "Usage: armador code-style-headers --fix|--check [paths...]"
        }
    }
}
