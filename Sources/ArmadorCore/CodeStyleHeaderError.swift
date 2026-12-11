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
    /// Neither the app's `organizationName` nor `COPYRIGHT_OWNER` names an owner, so no copyright line
    /// can be written or checked.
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
            No copyright owner: the header's copyright line needs the owner's name. Set `organizationName` \
            in the app's Project.swift, or COPYRIGHT_OWNER in the developer's own mise configuration \
            (`~/.config/mise/config.toml` [env]).
            """
        }
    }
}
