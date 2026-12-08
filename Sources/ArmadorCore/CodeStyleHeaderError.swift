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
    /// `COPYRIGHT_OWNER` is unset or blank, so no copyright line can be written or checked.
    case missingOwner

    /// The line printed on stderr.
    public var message: String {
        switch self {
        case let .missingPath(path):
            "Path does not exist: \(path)"
        case .missingMode:
            "Usage: armador code-style-headers --fix|--check [paths...]"
        case .missingOwner:
            """
            \(CodeStyleCopyright.ownerVariable) is not set: the header's copyright line needs the owner's \
            name. Set it in the app's mise.toml [env].
            """
        }
    }
}
