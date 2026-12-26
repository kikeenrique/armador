//
//  AppLocatorError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// Why the built app, or the bundle id to launch it by, cannot be named.
public enum AppLocatorError: Error, CustomStringConvertible, Equatable {
    /// The build settings name no products folder.
    case noBuiltProductsDir
    /// The scheme builds no app with a bundle id for the platform.
    case noBundleIdentifier(scheme: String, platform: Platform)
    /// The scheme builds more than one app for the platform, and none was asked for.
    case severalBundleIdentifiers(scheme: String, platform: Platform, identifiers: [String])

    public var description: String {
        switch self {
        case .noBuiltProductsDir:
            "xcodebuild -showBuildSettings returned no BUILT_PRODUCTS_DIR"
        case let .noBundleIdentifier(scheme, platform):
            """
            no bundle id known for scheme '\(scheme)' on \(platform.rawValue): it builds no app with a bundle id \
            for that platform in build/armador.json — pass --bundle-id, or run `mise run generate` after a \
            manifest change
            """
        case let .severalBundleIdentifiers(scheme, platform, identifiers):
            """
            scheme '\(scheme)' builds \(identifiers.count) apps for \(platform.rawValue) \
            (\(identifiers.joined(separator: ", "))) — pass the one to launch with --bundle-id
            """
        }
    }
}
