//
//  AssetCatalogTraitSetFilter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Keeps ``AssetCatalogTraitSetWarning`` away from xcsift, which under `-W -E` would fail a build on it, and
/// records each line it held back so the run can say so.
///
/// It wraps the pass's ``XcodebuildOutputBoundary``: a line the boundary refuses is not xcodebuild's, so it
/// is neither read nor recorded.
public struct AssetCatalogTraitSetFilter: ShellLineFilter {
    /// The boundary asked first, or `nil` where the producer prints nothing after xcodebuild's marker.
    public private(set) var boundary: XcodebuildOutputBoundary?

    /// Where the held-back lines go, or `nil` for a pass whose twin already records them.
    private let letThrough: LetThroughWarnings?

    /// A filter over `boundary` that records what it holds back in `letThrough`.
    public init(boundary: XcodebuildOutputBoundary?, recordingIn letThrough: LetThroughWarnings? = nil) {
        self.boundary = boundary
        self.letThrough = letThrough
    }

    /// Passes what the boundary passes, except the trait-set warning.
    public mutating func admits(_ line: String) -> Bool {
        guard boundary?.admits(line) ?? true else {
            return false
        }
        guard AssetCatalogTraitSetWarning.matches(line) else {
            return true
        }
        letThrough?.record(line)
        return false
    }
}
