//
//  ReleaseTagError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `release-all` has no tag to release (``ReleaseTag/resolve(typed:atHead:recorded:)``), or
/// `publish-release` none to file the build under (``ReleaseTag/toPublish(typed:recorded:)``).
///
/// `CustomStringConvertible` so the CLI prints a clean message.
public enum ReleaseTagError: Error, Equatable, CustomStringConvertible {
    /// No release tag was typed, points at `HEAD` or is recorded.
    case none
    /// Several release tags point at `HEAD`, so which one is meant is the person's to say.
    case severalAtHead([String])
    /// The tag typed for `publish-release` is not the recorded build's, as after a lone `archive`.
    case notTheRecordedBuild(typed: String, recorded: ReleaseVersion)

    /// The message the command line prints.
    public var description: String {
        switch self {
        case .none:
            "No release tag: start with `mise run release-tag`, push it, then run this."
        case let .severalAtHead(tags):
            "\(tags.count) release tags point at HEAD (\(tags.joined(separator: ", "))): type the one to release, "
                + "`mise run release-all <tag>`."
        case let .notTheRecordedBuild(typed, recorded):
            "The last archive is \(recorded.marketing) (\(recorded.build)), not the build of \(typed), as after a lone "
                + "`archive`: nothing is filed under that tag. Build the tag with `mise run release-all \(typed)`."
        }
    }
}
