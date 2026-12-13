//
//  Platform.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The three archives the delivery matrix produces (ADR-0002 facet b). iOS is universal
//  (iPhone + iPad ship from one archive); macOS and visionOS are their own. The `.xcarchive` is
//  distribution-type-agnostic — it is re-signed per `DistributionType` at export time.
//

import Foundation

public enum Platform: String, CaseIterable, Sendable {
    case iOS = "ios"
    case macOS = "macos"
    case visionOS = "visionos"

    /// The `-destination` value for a generic (device) archive.
    public var archiveDestination: String {
        switch self {
        case .iOS:
            "generic/platform=iOS"
        case .macOS:
            "generic/platform=macOS"
        case .visionOS:
            "generic/platform=visionOS"
        }
    }

    /// Exported artifact extension. macOS App Store distribution is a `.pkg`; iOS/visionOS are `.ipa`.
    public var artifactExtension: String {
        switch self {
        case .macOS:
            "pkg"
        case .iOS,
             .visionOS:
            "ipa"
        }
    }

    /// Parse a comma-separated platform list (`"ios,macos,visionos"`), trimming whitespace and rejecting
    /// unknown/empty input. Shared by `release-all` / `upload-all` so both accept the same syntax.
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
            return platform
        }
    }
}
