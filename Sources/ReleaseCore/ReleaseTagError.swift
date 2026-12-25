//
//  ReleaseTagError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `release-all` has no tag to release (``ReleaseTag/resolve(typed:atHead:recorded:)``).
///
/// `CustomStringConvertible` so the CLI prints a clean message.
public enum ReleaseTagError: Error, Equatable, CustomStringConvertible {
    /// No release tag was typed, points at `HEAD` or is recorded.
    case none
    /// Several release tags point at `HEAD`, so which one is meant is the person's to say.
    case severalAtHead([String])

    /// The message the command line prints.
    public var description: String {
        switch self {
        case .none:
            "No release tag: start with `mise run release-tag`, push it, then run this."
        case let .severalAtHead(tags):
            "\(tags.count) release tags point at HEAD (\(tags.joined(separator: ", "))): type the one to release, "
                + "`mise run release-all <tag>`."
        }
    }
}
