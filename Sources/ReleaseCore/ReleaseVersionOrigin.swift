//
//  ReleaseVersionOrigin.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Where the version an archive is stamped with comes from.
public enum ReleaseVersionOrigin: Equatable, Sendable {
    /// `release-all` builds the tag of this name.
    case tag(String)
    /// `release-all --trial` computed one version for all its platforms.
    case trial
    /// A lone `archive`: each value is the command line's when given there, else computed now.
    case command(marketingGiven: Bool, buildGiven: Bool)

    /// Whether `release-all` runs the archive.
    public var isReleaseAll: Bool {
        switch self {
        case .tag,
             .trial:
            true
        case .command:
            false
        }
    }

    private var phrase: String {
        switch self {
        case let .tag(name):
            "both from the tag \(name)"
        case .trial:
            "both computed once for this whole trial"
        case .command(marketingGiven: false, buildGiven: false):
            "both computed now"
        case .command(marketingGiven: true, buildGiven: false):
            "the version from --marketing, the build computed now"
        case .command(marketingGiven: false, buildGiven: true):
            "the version computed now, the build from --build"
        case .command(marketingGiven: true, buildGiven: true):
            "from --marketing and --build"
        }
    }

    /// The line `archive` prints before it builds: the two values it stamps, where they come from, and
    /// that the version settings of the app's manifests are not the source.
    public func stampLine(_ version: ReleaseVersion) -> String {
        "▶︎ stamping version \(version.marketing), build \(version.build): \(phrase), not from the manifests' version settings"
    }
}
