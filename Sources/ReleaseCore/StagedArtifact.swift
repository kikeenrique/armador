//
//  StagedArtifact.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The build number each staged `.ipa`/`.pkg` was exported from, kept next to it as `<artifact>.build`.
//  It lets `release-all` keep another platform's artifact from the same build (per-platform runs of one
//  tag) while still clearing a stale one, lets `retain` leave out an artifact from another build, and
//  lets `testflight` and `upload-all` refuse artifacts from different builds, or from a build no release
//  tag names (`StagedRelease`).
//

import Foundation

public enum StagedArtifact {
    public static func buildURL(_ platform: Platform, _ type: DistributionType, layout: ReleaseLayout) -> URL {
        layout.artifactURL(platform, type).appendingPathExtension("build")
    }

    public static func recordBuild(_ build: String,
                                   _ platform: Platform,
                                   _ type: DistributionType,
                                   layout: ReleaseLayout) throws {
        try Data(build.utf8).write(to: buildURL(platform, type, layout: layout), options: .atomic)
    }

    /// The build the staged artifact was exported from; nil when nothing is staged or it has no record.
    public static func build(_ platform: Platform, _ type: DistributionType, layout: ReleaseLayout) -> String? {
        guard FileManager.default.fileExists(atPath: layout.artifactURL(platform, type).path),
              let data = try? Data(contentsOf: buildURL(platform, type, layout: layout)),
              let text = String(bytes: data, encoding: .utf8)
        else {
            return nil
        }
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// What `release-all` clears before staging `targets` under `build`: every target's artifacts, plus
    /// any other platform's staged under a different or unknown build.
    public static func toClear(for targets: [Platform],
                               build: String,
                               layout: ReleaseLayout) -> [(Platform, DistributionType)] {
        Platform.releasable.flatMap { platform in
            DistributionType.allCases.compactMap { type -> (Platform, DistributionType)? in
                if targets.contains(platform) {
                    return (platform, type)
                }
                guard FileManager.default.fileExists(atPath: layout.artifactURL(platform, type).path) else {
                    return nil
                }
                return self.build(platform, type, layout: layout) == build ? nil : (platform, type)
            }
        }
    }

    /// Every platform with a `type` artifact staged under `build` — what `upload-all` can send after
    /// per-platform `release-all` runs of one tag.
    public static func platforms(stagedUnder build: String,
                                 _ type: DistributionType,
                                 layout: ReleaseLayout) -> [Platform] {
        Platform.releasable.filter { self.build($0, type, layout: layout) == build }
    }

    public static func remove(_ platform: Platform, _ type: DistributionType, layout: ReleaseLayout) {
        try? FileManager.default.removeItem(at: layout.artifactURL(platform, type))
        try? FileManager.default.removeItem(at: buildURL(platform, type, layout: layout))
    }
}
