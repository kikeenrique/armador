//
//  StagedReleaseError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why `upload-all` does not send the staged artifacts (``StagedRelease/check(_:tags:record:)``).
///
/// `CustomStringConvertible` so the CLI prints a clean message.
public enum StagedReleaseError: Error, Equatable, CustomStringConvertible {
    /// The artifacts of several platforms come from different builds, or one has no record of its build.
    case severalBuilds([StagedRelease.Artifact])
    /// The one platform's artifact is missing, or has no record of its build.
    case unknownBuild(Platform)
    /// No release tag names the build, as after a lone `archive`.
    case untagged(build: String, platforms: [Platform])
    /// The build carries a release tag's version, and was archived from another commit than the tag's.
    case otherCommit(tag: String, tagCommit: String, buildCommit: String)

    /// The message the command line prints.
    public var description: String {
        switch self {
        case let .severalBuilds(artifacts):
            let listed = artifacts.map { "\($0.platform.rawValue)=\($0.build ?? "unknown")" }.joined(separator: ", ")
            return "Staged app-store artifacts are not from one build (\(listed)). Re-export them from the same build."
        case let .unknownBuild(platform):
            return "No app-store artifact with a recorded build is staged for \(platform.rawValue). "
                + "Build the release with `mise run release-all`."
        case let .untagged(build, platforms):
            let list = platforms.map(\.rawValue).joined(separator: ", ")
            let single = platforms.map { "`mise run testflight \($0.rawValue)`" }.joined(separator: ", ")
            return "The staged app-store build \(build) (\(list)) is no release's: no release tag names it, as after a lone "
                + "`archive`. Build the release with `mise run release-all`, or send this build on its own with \(single)."
        case let .otherCommit(tag, tagCommit, buildCommit):
            return "The staged app-store build carries \(tag)'s version but was archived from \(buildCommit.prefix(12)), not "
                + "the tag's commit \(tagCommit.prefix(12)). Check out the tag's commit and run `mise run release-all \(tag)`."
        }
    }
}
