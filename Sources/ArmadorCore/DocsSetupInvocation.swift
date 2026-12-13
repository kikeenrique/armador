//
//  DocsSetupInvocation.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The two `tuist` steps of `docs-setup` — warm the external dependencies' binary cache, then
/// regenerate to link them — and their lines.
public enum DocsSetupInvocation {
    /// The lines before the warm-up.
    public static let warmLines = [
        "Warming Tuist binary cache for external dependencies...",
        "(Takes a few minutes once; subsequent doc builds will be much faster)"
    ]

    /// The line before the regeneration.
    public static let generateLine = "Regenerating workspace with cached binaries..."

    /// The last line.
    public static let doneLine = "Done. External dependencies are now pre-compiled. Run 'mise run docs'."

    /// `tuist`'s arguments to warm the external dependencies' binary cache of the Tuist project in
    /// `workspaceDirectory` (``WorkspaceLocation``; empty for the repository root).
    public static func warmArguments(workspaceDirectory: String = WorkspaceLocation.directory) -> [String] {
        ["cache", "warm", "--cache-profile", "only-external"]
            + WorkspaceLocation.tuistPathArguments(directory: workspaceDirectory)
    }

    /// `tuist`'s arguments to regenerate the workspace in `workspaceDirectory` without opening Xcode.
    public static func generateArguments(workspaceDirectory: String = WorkspaceLocation.directory) -> [String] {
        ["generate", "--no-open"] + WorkspaceLocation.tuistPathArguments(directory: workspaceDirectory)
    }
}
