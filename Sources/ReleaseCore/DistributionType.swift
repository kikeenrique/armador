//
//  DistributionType.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  The opt-in export "menu" (ADR-0002 facet b). One archive per platform is re-exported per requested
//  type; a typical release exports `app-store` only. `method` takes the modern names `xcodebuild -help`
//  lists; the old aliases (`app-store`/`ad-hoc`/`development`) still parse, but the CLI emits the
//  modern ones.
//

import Foundation

public enum DistributionType: String, CaseIterable, Sendable {
    case appStore = "app-store"
    case adHoc = "ad-hoc"
    case development
    case developerID = "developer-id"

    /// The modern `ExportOptions` `method` value.
    public var method: String {
        switch self {
        case .appStore:
            "app-store-connect"
        case .adHoc:
            "release-testing"
        case .development:
            "debugging"
        case .developerID:
            "developer-id"
        }
    }

    /// Filename tag: `ExampleApp-ios-<tag>.ipa`.
    public var artifactTag: String {
        switch self {
        case .appStore:
            "appstore"
        case .adHoc:
            "adhoc"
        case .development:
            "development"
        case .developerID:
            "developerid"
        }
    }

    /// Only `app-store` artifacts are uploaded to App Store Connect (ADR-0002 facet d).
    public var isUploadable: Bool {
        self == .appStore
    }

    /// Distribution-type availability per platform (from the `xcodebuild -help` matrix):
    /// ad-hoc is iOS/visionOS only (not Mac); developer-id is macOS only. None supports watchOS, whose
    /// app ships inside its iOS app's artifact, or tvOS, which armador does not release.
    public func supports(_ platform: Platform) -> Bool {
        guard platform.isReleasable else {
            return false
        }
        return switch self {
        case .adHoc:
            platform != .macOS
        case .developerID:
            platform == .macOS
        case .appStore,
             .development:
            true
        }
    }
}
