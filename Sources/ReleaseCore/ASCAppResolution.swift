//
//  ASCAppResolution.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// How a query finds the App Store Connect app it targets.
///
/// The app id is account-specific, so the repo carries none. `ASC_APP_ID`, when set in the untracked
/// `.env.local` or the CI service's variables, is an override taken as-is; otherwise the app is looked up
/// by the bundle id the repo does carry (the default scheme's, in `build/armador.json`), which the API key's team
/// can see without any further configuration.
public enum ASCAppResolution: Equatable, Sendable {
    /// `ASC_APP_ID` names the app directly; no lookup is made.
    case explicit(appID: String)
    /// The app is the one App Store Connect lists under this bundle id.
    case lookup(bundleID: String)

    /// Picks the route from the two variables, each trimmed; a blank value counts as unset.
    ///
    /// Throws ``ASCAppIDError/missing`` when neither is set, before any request is made.
    public static func resolve(appID: String?, bundleID: String?) throws -> ASCAppResolution {
        if let appID = nonBlank(appID) {
            return .explicit(appID: appID)
        }
        if let bundleID = nonBlank(bundleID) {
            return .lookup(bundleID: bundleID)
        }
        throw ASCAppIDError.missing
    }

    /// The one app id among the apps a bundle-id lookup returned.
    ///
    /// A bundle id names at most one app, so more than one match means the filter did not apply and
    /// guessing would query the wrong app. `keyID` names the API key whose team was searched.
    public static func singleMatch(_ appIDs: [String], bundleID: String, keyID: String) throws -> String {
        switch appIDs.count {
        case 1:
            appIDs[0]
        case 0:
            throw ASCAppIDError.noAppForBundleID(bundleID: bundleID, keyID: keyID)
        default:
            throw ASCAppIDError.ambiguousBundleID(bundleID: bundleID, appIDs: appIDs)
        }
    }

    private static func nonBlank(_ value: String?) -> String? {
        guard let trimmed = value?.trimmingCharacters(in: .whitespacesAndNewlines), !trimmed.isEmpty else {
            return nil
        }
        return trimmed
    }
}
