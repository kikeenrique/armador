//
//  Platform.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The platforms armador builds and tests for. Every one but watchOS is also an archive the delivery
//  matrix produces (ADR-0002 facet b): iOS is universal (iPhone + iPad ship from one archive); macOS,
//  visionOS and tvOS are their own. The `.xcarchive` is distribution-type-agnostic — it is re-signed per
//  `DistributionType` at export time. watchOS is tested and built only: a watch app ships inside its iOS
//  app's archive, so it is never released on its own. Running an app and capturing its screen, crashes
//  and logs is a set of its own, which tvOS is not in.
//

import Foundation

public enum Platform: String, CaseIterable, Sendable {
    case iOS = "ios"
    case macOS = "macos"
    case visionOS = "visionos"
    case watchOS = "watchos"
    case tvOS = "tvos"

    /// The platforms armador archives, exports and uploads: every one but watchOS.
    public static let releasable: [Platform] = allCases.filter(\.isReleasable)

    /// Whether armador releases the platform; false for watchOS alone, whose app ships inside its iOS app.
    public var isReleasable: Bool {
        switch self {
        case .iOS,
             .macOS,
             .visionOS,
             .tvOS:
            true
        case .watchOS:
            false
        }
    }

    /// Whether armador runs an app of the platform and reads its screen, crashes and logs (`run`, `shot`,
    /// `crashes`, `sim-logs`); false for watchOS and tvOS. Apart from ``isReleasable``: tvOS is released
    /// and not run.
    public var supportsRunAndCapture: Bool {
        switch self {
        case .iOS,
             .macOS,
             .visionOS:
            true
        case .watchOS,
             .tvOS:
            false
        }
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
        case .tvOS:
            "generic/platform=tvOS"
        case .watchOS:
            nil
        }
    }

    /// Exported artifact extension. macOS App Store distribution is a `.pkg`; iOS, visionOS and tvOS are
    /// `.ipa`. watchOS names the `.ipa` its app travels in: no ``DistributionType`` supports it, so no
    /// command stages one.
    public var artifactExtension: String {
        switch self {
        case .macOS:
            "pkg"
        case .iOS,
             .visionOS,
             .watchOS,
             .tvOS:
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

    /// Throws ``PlatformSupportError`` when `command`, a release command, cannot work on this platform
    /// (``isReleasable``); `command` is named in the message as the user typed it.
    public func requireReleasable(by command: String) throws(PlatformSupportError) {
        guard isReleasable else {
            throw PlatformSupportError(platform: self, command: command)
        }
    }

    /// Throws ``PlatformSupportError`` when `command`, one that runs the app or reads its screen, crashes
    /// or logs, cannot work on this platform (``supportsRunAndCapture``).
    public func requireRunAndCapture(by command: String) throws(PlatformSupportError) {
        guard supportsRunAndCapture else {
            throw PlatformSupportError(platform: self, command: command)
        }
    }
}
