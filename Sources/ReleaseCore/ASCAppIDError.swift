//
//  ASCAppIDError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Errors resolving the App Store Connect app id. `CustomStringConvertible` so the CLI prints a clean
/// message.
public enum ASCAppIDError: Error, Equatable, CustomStringConvertible {
    /// Neither `ASC_APP_ID` nor the default scheme's bundle id is known, so there is nothing to find the app by.
    case missing
    /// The API key's team has no app with this bundle id.
    case noAppForBundleID(bundleID: String, keyID: String)
    /// More than one app came back for one bundle id.
    case ambiguousBundleID(bundleID: String, appIDs: [String])

    public var description: String {
        switch self {
        case .missing:
            """
            Neither ASC_APP_ID nor the default scheme's bundle id is known, so there is no way to find the \
            app in App Store Connect. The bundle id comes from build/armador.json (`mise run generate`); or set ASC_APP_ID \
            (the app's Apple ID, App Information › Apple ID) in the untracked .env.local or the CI \
            service's variables (see documentation/specs/testflight-delivery.md § Authentication).
            """
        case let .noAppForBundleID(bundleID, keyID):
            """
            App Store Connect lists no app with bundle id \(bundleID) for the team of API key \(keyID). \
            Check that the key belongs to the team that owns the app, or set ASC_APP_ID to the app's \
            Apple ID to skip the lookup.
            """
        case let .ambiguousBundleID(bundleID, appIDs):
            """
            App Store Connect lists \(appIDs.count) apps for bundle id \(bundleID) \
            (\(appIDs.joined(separator: ", "))); set ASC_APP_ID to the one to query.
            """
        }
    }
}
