//
//  CodeStyleHeaderError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `code-style-headers` could not run — exit 1, like a mismatch.
public enum CodeStyleHeaderError: Error, Equatable {
    /// A path argument that does not exist.
    case missingPath(String)
    /// Neither `--check` nor `--fix` was given.
    case missingMode
    /// Neither `COPYRIGHT_OWNER`, the app's `organizationName` nor the developer's armador file names an
    /// owner, so no copyright line can be written or checked.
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
            No copyright owner: the header's copyright line needs the owner's name. Set `copyright_owner` \
            in the developer's armador file (`~/.config/armador/config.toml`, [general] or [app.<name>]; \
            `armador config --init` writes it), `organizationName` in the app's Project.swift, or \
            COPYRIGHT_OWNER in the environment.
            """
        }
    }
}
