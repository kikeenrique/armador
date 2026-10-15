//
//  CodeStyleHeaderMode.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// What `code-style-headers` does with a file whose header is not the module-aware one.
public enum CodeStyleHeaderMode: String, Sendable {
    /// Report it (exit 1); write nothing.
    case check = "--check"
    /// Rewrite it in place.
    case fix = "--fix"
}
