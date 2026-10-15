//
//  DocsSetupInvocation.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador docs-setup`: the one-time warm-up that makes doc builds faster — Tuist's binary cache is
//  warmed for the external dependencies only, then the workspace is regenerated to link those
//  prebuilt binaries. Each tuist step's failure stops the run with tuist's exit code.
//

/// The two `tuist` steps of `docs-setup` and their lines.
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

    /// `tuist`'s arguments to warm the external dependencies' binary cache.
    public static func warmArguments() -> [String] {
        ["cache", "warm", "--cache-profile", "only-external"]
    }

    /// `tuist`'s arguments to regenerate the workspace without opening Xcode.
    public static func generateArguments() -> [String] {
        ["generate", "--no-open"]
    }
}
