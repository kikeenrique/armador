//
//  ScratchScope.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Which of the two scratch directories `armador clean-scratch` empties. The raw value is the word
//  its closing line prints (`clean-scratch: done (default, 3 entries)`), so the unflagged run keeps
//  saying `default` although it clears exactly what `--tmp` clears.
//

/// The scope of one `clean-scratch` run.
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
