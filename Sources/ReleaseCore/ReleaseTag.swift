//
//  ReleaseTag.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The tag `release-all` releases, and where it was found.
public struct ReleaseTag: Equatable, Sendable {
    /// Where the tag was found.
    public enum Origin: Equatable, Sendable {
        /// Typed on the command line.
        case typed
        /// The one release tag that points at `HEAD`.
        case head
        /// The version record (``VersionState``).
        case record
    }

    /// The tag's name.
    public let name: String
    /// The version the name holds.
    public let version: ReleaseVersion
    /// Where the tag was found.
    public let origin: Origin
    /// The line to print before the release starts, or nil when there is nothing to say.
    public let note: String?

    /// `recorded` is given only when the tag was chosen over the record, which is when a difference is news.
    private init(_ name: String, origin: Origin, recorded: ReleaseVersion? = nil) throws(ReleaseTagError) {
        guard let version = ReleaseVersion(tag: name) else {
            throw .none
        }
        self.name = name
        self.version = version
        self.origin = origin
        if let recorded, recorded != version {
            note = "↷ the version record holds \(recorded.marketing) (\(recorded.build)), as a lone `archive` leaves it: "
                + "releasing the tag at HEAD, \(name)"
        } else {
            note = nil
        }
    }

    /// Decides the tag to release from the one `typed`, the release tags `atHead` and the version
    /// `recorded` in the build folder, in that order.
    ///
    /// `HEAD` comes before the record because a release builds `HEAD` anyway, while every archive rewrites
    /// the record: after a lone one it names a version nobody tagged.
    public static func resolve(typed: String?,
                               atHead: [String],
                               recorded: ReleaseVersion?) throws(ReleaseTagError) -> ReleaseTag {
        if let typed {
            return try ReleaseTag(typed, origin: .typed)
        }
        guard atHead.count <= 1 else {
            throw .severalAtHead(atHead)
        }
        if let name = atHead.first {
            return try ReleaseTag(name, origin: .head, recorded: recorded)
        }
        guard let recorded else {
            throw .none
        }
        return try ReleaseTag(recorded.tag, origin: .record)
    }

    /// The tag `publish-release` files the `recorded` build under: that build's own.
    ///
    /// The build filed is always the record's, so a tag `typed` for another one is refused: the GitHub
    /// Release would carry a name its files do not have.
    public static func toPublish(typed: String?, recorded: ReleaseVersion) throws(ReleaseTagError) -> String {
        if let typed, typed != recorded.tag {
            throw .notTheRecordedBuild(typed: typed, recorded: recorded)
        }
        return recorded.tag
    }
}
