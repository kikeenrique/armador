//
//  ReleaseTrial.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What `release-all --trial` builds, and what it says about it.
public struct ReleaseTrial: Equatable, Sendable {
    /// The one version every platform of the trial carries.
    public let version: ReleaseVersion
    /// The commit `HEAD` is at.
    public let commit: String
    /// Whether tracked files have changes the commit does not hold.
    public let hasUncommittedChanges: Bool

    /// What is built: the commit, and that there is more than the commit when there is.
    public var source: String {
        "\(commit.prefix(12))\(hasUncommittedChanges ? " + uncommitted changes" : "")"
    }

    /// The line a trial opens with.
    public var openingLine: String {
        "↷ trial: no tag is needed and the working tree's state is not checked; building \(source)"
    }

    public init(version: ReleaseVersion, commit: String, hasUncommittedChanges: Bool) {
        self.version = version
        self.commit = commit
        self.hasUncommittedChanges = hasUncommittedChanges
    }

    /// Why a trial refuses its command line, or nil. A tag names a real release, and the two flags change
    /// only its upload: accepted in silence, each would suggest the trial has that step.
    public static func refusal(tag: String?, noUpload: Bool, skipUploadCheck: Bool) -> String? {
        if let tag {
            return "--trial builds HEAD and takes no tag (\(tag)): drop one of the two."
        }
        let flags = (noUpload ? ["--no-upload"] : []) + (skipUploadCheck ? ["--skip-upload-check"] : [])
        guard !flags.isEmpty else {
            return nil
        }
        return "--trial uploads nothing and runs no upload check: drop \(flags.joined(separator: " and "))."
    }

    /// The closing summary for `platforms`, exported and, unless `skipValidate`, validated.
    public func summary(platforms: [Platform], skipValidate: Bool) -> String {
        let list = platforms.map(\.rawValue).joined(separator: ",")
        let done = skipValidate ? "archived and exported, NOT validated (--skip-validate)" : "archived, exported and validated"
        return """
        ✓ TRIAL only: nothing was tagged, published or uploaded.
          \(list): \(done), as \(version.marketing) (\(version.build)), from \(source).
          A real release computes its own version and build number in its tag: mise run release-tag
        """
    }
}
