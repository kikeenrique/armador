//
//  Platform.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The platforms armador builds and tests for. Three of them are also archives the delivery matrix
//  produces (ADR-0002 facet b): iOS is universal (iPhone + iPad ship from one archive); macOS and
//  visionOS are their own. The `.xcarchive` is distribution-type-agnostic — it is re-signed per
//  `DistributionType` at export time. watchOS is tested and built only: a watch app ships inside its
//  iOS app's archive, so it is never released on its own.
//

import Foundation

public enum Platform: String, CaseIterable, Sendable {
    case iOS = "ios"
    case macOS = "macos"
    case visionOS = "visionos"
    case watchOS = "watchos"

    /// The platforms that are archived, exported and uploaded on their own: every one but watchOS.
    public static let releasable: [Platform] = allCases.filter(\.isReleasable)

    /// Whether the platform ships an archive of its own; false for watchOS.
    public var isReleasable: Bool {
        self != .watchOS
    }

    /// The `-destination` value for a generic (device) archive; nil for watchOS, which has no archive
    /// of its own.
    public var archiveDestination: String? {
        switch self {
        case .iOS:
            "generic/platform=iOS"
        case .macOS:
            "generic/platform=macOS"
        case .visionOS:
            "generic/platform=visionOS"
        case .watchOS:
            nil
        }
    }

    /// Exported artifact extension. macOS App Store distribution is a `.pkg`; iOS/visionOS are `.ipa`.
    /// watchOS names the `.ipa` its app travels in: no ``DistributionType`` supports it, so no command
    /// stages one of its own.
    public var artifactExtension: String {
        switch self {
        case .macOS:
            "pkg"
        case .iOS,
             .visionOS,
             .watchOS:
            "ipa"
        }
    }

    /// Parse a comma-separated platform list (`"ios,macos,visionos"`), trimming whitespace and rejecting
    /// unknown/empty input and a platform that is not released on its own. Shared by `release-all` /
    /// `upload-all` so both accept the same syntax.
    public static func parse(list raw: String) throws -> [Platform] {
        let parts = raw
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else {
            throw PlatformListError.empty
        }
        return try parts.map { part in
            guard let platform = Platform(rawValue: part) else {
                throw PlatformListError.unknown(part)
            }
            try platform.requireReleasable(by: "--platforms")
            return platform
        }
    }

    /// Throws ``PlatformSupportError`` when `command` cannot work on this platform, a test-and-build
    /// one; `command` is named in the message as the user typed it.
    public func requireReleasable(by command: String) throws(PlatformSupportError) {
        guard isReleasable else {
            throw PlatformSupportError(platform: self, command: command)
        }
    }
}
