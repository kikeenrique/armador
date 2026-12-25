//
//  ReleasePlan.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which steps `release-all` runs, in order, for a real release and for a trial.
///
/// One function decides both, so a trial cannot drift from the release it rehearses: per platform the two
/// run the same steps, and only what comes before and after them differs.
public enum ReleasePlan {
    /// One step of `release-all`.
    public enum Step: Equatable, Sendable {
        /// The release gate (``ReleaseGate``): the tag is pushed and is what gets built.
        case requirePushedTag
        /// Clears the staged artifacts another build could be mistaken for (``StagedArtifact``).
        case clearStagedArtifacts
        /// Empties the trial's own folder (``ReleaseLayout/trial``).
        case clearTrial
        /// Archives the platform.
        case archive(Platform)
        /// Runs the app's archive audit, straight after the archive: it may read intermediates the next
        /// archive replaces.
        case auditArchive(Platform)
        /// Exports the platform's archive for the App Store.
        case exportAppStore(Platform)
        /// Validates the platform's export against App Store Connect.
        case validate(Platform)
        /// Creates the GitHub Release, before the upload so the bytes are kept even if the upload fails.
        case gitHubRelease
        /// Uploads every platform's export, the app's upload check first.
        case upload
    }

    /// The steps for `platforms`. A trial tags, publishes and uploads nothing, so `noUpload` changes only
    /// a real release.
    public static func steps(trial: Bool, platforms: [Platform], skipValidate: Bool, noUpload: Bool) -> [Step] {
        let before: [Step] = trial ? [.clearTrial] : [.requirePushedTag, .clearStagedArtifacts]
        let builds = platforms.flatMap { platform -> [Step] in
            [.archive(platform), .auditArchive(platform), .exportAppStore(platform)]
                + (skipValidate ? [] : [.validate(platform)])
        }
        let after: [Step] = trial ? [] : [.gitHubRelease] + (noUpload ? [] : [.upload])
        return before + builds + after
    }
}
