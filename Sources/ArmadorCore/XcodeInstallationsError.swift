//
//  XcodeInstallationsError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Why ``XcodeInstallations`` could not name ONE Xcode for the branch's pin.
///
/// Both cases are fatal and both point at the same line: `XCODE_VERSION` in `mise.toml` `[env]`. The
/// message is what a reader sees when `mise` fails to render its environment, so it says what was
/// searched and what to do, not how to override anything — there is no override.
public enum XcodeInstallationsError: Error, CustomStringConvertible, Equatable {
    /// No installed Xcode reports that version — a pin ahead of (or behind) this host's installs.
    case notInstalled(version: String, roots: [String])

    /// Several distinct bundles do. Refused rather than resolved: picking one silently is how a lane
    /// renders snapshot references from an Xcode nobody chose. Symbolic-link aliases of one bundle are
    /// collapsed before this is counted, so `paths` holds canonical (link-resolved) bundle paths — real
    /// copies only.
    case ambiguous(version: String, paths: [String])

    public var description: String {
        switch self {
        case let .notInstalled(version, roots):
            """
            xcode-locate: no installed Xcode reports version \(version) (searched \
            \(roots.joined(separator: ", "))). XCODE_VERSION in mise.toml [env] is the pin — install \
            that Xcode, or change the pin (and codemagic.yaml's `xcode:`) together. \
            \(XcodeInstallations.shortVersionKey) is matched in full, so 26.6 does not match 26.6.1.
            """
        case let .ambiguous(version, paths):
            """
            xcode-locate: \(paths.count) installed Xcodes report version \(version) — \
            \(paths.joined(separator: ", ")). Ambiguity is refused, not resolved: remove or rename one.
            """
        }
    }
}
