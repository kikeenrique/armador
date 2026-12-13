//
//  ReleaseManifest.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The Codable release record stored alongside the artifacts in the per-tag GitHub Release (ADR-0002
//  facet d). It is the human-auditable "what shipped" complement to the binaries: marketing/build
//  version, commit, platforms + types produced, and a SHA-256 per artifact so a retained file can be
//  verified byte-exact later (signed builds aren't reproducible, but a retained one is checkable).
//

import Foundation

public struct ReleaseManifest: Codable, Equatable, Sendable {
    public struct Artifact: Codable, Equatable, Sendable {
        public let platform: String
        public let distributionType: String
        public let fileName: String
        public let sha256: String
        public let byteCount: Int

        public init(platform: Platform, distributionType: DistributionType, fileName: String, sha256: String, byteCount: Int) {
            self.platform = platform.rawValue
            self.distributionType = distributionType.rawValue
            self.fileName = fileName
            self.sha256 = sha256
            self.byteCount = byteCount
        }
    }

    public let tag: String
    public let marketingVersion: String
    public let buildNumber: String
    public let commit: String
    public let createdAtUTC: String
    public let artifacts: [Artifact]

    public init(tag: String, version: ReleaseVersion, commit: String, createdAtUTC: String, artifacts: [Artifact]) {
        self.tag = tag
        marketingVersion = version.marketing
        buildNumber = version.build
        self.commit = commit
        self.createdAtUTC = createdAtUTC
        self.artifacts = artifacts
    }

    /// The creation time to record: an existing record of the same build keeps its own, so a re-run of
    /// `retain` (after `release-all`, or after a failed tag check) does not rewrite it and leave the
    /// committed record behind the GitHub Release's.
    public static func createdAtUTC(existingRecord: Data?, build: String, now: Date) -> String {
        if let existingRecord,
           let existing = try? JSONDecoder().decode(ReleaseManifest.self, from: existingRecord),
           existing.buildNumber == build {
            return existing.createdAtUTC
        }
        return ISO8601DateFormatter().string(from: now)
    }

    /// Pretty-printed, key-sorted JSON so the manifest diffs cleanly in the git-tracked release record.
    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(self)
    }
}
