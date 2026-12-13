//
//  RoadmapInboundRewrite.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// One link target a rotation re-points because the file it named is removed.
public struct RoadmapInboundRewrite: Equatable, Sendable {
    /// The linking file's path, as it was given.
    public let path: String
    /// The 1-based line the link sits on.
    public let line: Int
    /// The target as written.
    public let oldTarget: String
    /// The target that replaces it.
    public let newTarget: String

    /// `  relink  <path>:<line>: <old> → <new>`, as `armador roadmap rotate` prints it.
    public var summaryLine: String {
        "  relink  \(path):\(line): \(oldTarget) → \(newTarget)"
    }

    /// Creates a rewrite of `oldTarget` to `newTarget` on `line` of `path`.
    public init(path: String, line: Int, oldTarget: String, newTarget: String) {
        self.path = path
        self.line = line
        self.oldTarget = oldTarget
        self.newTarget = newTarget
    }
}
