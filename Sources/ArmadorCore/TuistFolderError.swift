//
//  TuistFolderError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why ``TuistFolder/locate(root:fileManager:)`` found no single folder of Tuist manifests.
public enum TuistFolderError: Error, Equatable, Sendable {
    /// No `Workspace.swift` or `Project.swift` at the root or one level down.
    case none
    /// Several folders hold one; their repository-relative paths (`.` for the root).
    case several([String])

    /// The message, naming what was found and the way out.
    public var message: String {
        switch self {
        case .none:
            "✗ no Workspace.swift or Project.swift at the repository root or in a folder one level down: "
                + "armador finds the app's Tuist manifests there."
        case let .several(folders):
            "✗ several folders hold Tuist manifests (\(folders.joined(separator: ", "))): "
                + "name the one to use with `armador generate --workspace-dir <folder>`."
        }
    }
}
