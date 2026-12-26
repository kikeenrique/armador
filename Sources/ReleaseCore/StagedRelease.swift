//
//  StagedRelease.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Whether the staged artifacts are one release's: the only ones `testflight` and `upload-all` send and
/// `publish-release` files.
public enum StagedRelease {
    /// One platform's staged artifact.
    public struct Artifact: Equatable, Sendable {
        /// The platform it is for.
        public let platform: Platform
        /// The build it was exported from (``StagedArtifact``); nil when nothing is staged or it has no record.
        public let build: String?

        /// The staged artifact of `platform`, exported from `build`.
        public init(platform: Platform, build: String?) {
            self.platform = platform
            self.build = build
        }
    }

    /// The version record (``VersionState``): what the last archive was stamped with, and its commit.
    public struct Record: Equatable, Sendable {
        /// The version the last archive was stamped with.
        public let version: ReleaseVersion
        /// The commit it was built from; nil when the record has none.
        public let commit: String?

        /// A record of `version`, built from `commit`.
        public init(version: ReleaseVersion, commit: String?) {
            self.version = version
            self.commit = commit
        }

        /// The record in `layout`; nil when it has none.
        public static func read(_ layout: ReleaseLayout) -> Record? {
            VersionState.read(layout).map { Record(version: $0, commit: VersionState.readCommit(layout)) }
        }
    }

    /// The app-store artifact staged in `layout` for each of `platforms`, with the build it records.
    public static func appStoreArtifacts(_ platforms: [Platform], layout: ReleaseLayout) -> [Artifact] {
        platforms.map { Artifact(platform: $0, build: StagedArtifact.build($0, .appStore, layout: layout)) }
    }

    /// Stops an upload or a GitHub Release of `artifacts` that are not one release's: one build, whose
    /// version a release tag names, archived from that tag's commit. `tags` holds the commit of each local
    /// release tag by name.
    ///
    /// The tag decides and not which command made the archive, so a step redone by hand with the tag's
    /// version counts as the release's. The `record` is of the last archive, which may be a later one than
    /// the staged export's, so it is asked only when it holds the same build.
    public static func check(_ artifacts: [Artifact], tags: [String: String], record: Record?) throws(StagedReleaseError) {
        let builds = artifacts.map(\.build)
        if artifacts.count > 1, Set(builds).count != 1 || builds.contains(nil) {
            throw .severalBuilds(artifacts)
        }
        guard let first = artifacts.first else {
            return
        }
        guard let build = first.build else {
            throw .unknownBuild(first.platform)
        }
        let untagged = StagedReleaseError.untagged(build: build, platforms: artifacts.map(\.platform))
        guard let record, record.version.build == build else {
            guard tags.keys.contains(where: { ReleaseVersion(tag: $0)?.build == build }) else {
                throw untagged
            }
            return
        }
        guard let tagCommit = tags[record.version.tag] else {
            throw untagged
        }
        if let commit = record.commit, !commit.isEmpty, commit != tagCommit {
            throw .otherCommit(tag: record.version.tag, tagCommit: tagCommit, buildCommit: commit)
        }
    }
}
