//
//  ScratchScope.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The scope of one `clean-scratch` run. The raw value is the word its closing line prints
/// (`clean-scratch: done (default, 3 entries)`), which is why the unflagged run reads `default`
/// although it clears what `--tmp` clears.
public enum ScratchScope: String, Sendable, CaseIterable {
    /// No scope flag: `tmp/`, reported as `default`.
    case unspecified = "default"
    /// `--build`: `build/`.
    case build
    /// `--tmp`: `tmp/`.
    case tmp
    /// `--all`: `build/`, then `tmp/`.
    case all

    /// The scratch directories this scope empties, in the order they are listed.
    public var directories: [String] {
        switch self {
        case .unspecified,
             .tmp:
            [ScratchCleanPlan.tmpDirectory]
        case .build:
            [ScratchCleanPlan.buildDirectory]
        case .all:
            [ScratchCleanPlan.buildDirectory, ScratchCleanPlan.tmpDirectory]
        }
    }
}
