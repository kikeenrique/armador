//
//  ASCAppID.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The App Store Connect app id a query targets, required before any request is made.
///
/// The id is account-specific, so the repo carries no value for it: `ASC_APP_ID` comes from the
/// untracked `.env.local` or the CI service's variables (spec § Authentication). An unset id fails here,
/// before the network, rather than asking App Store Connect about an empty app.
public enum ASCAppID {
    /// Returns `value` trimmed of surrounding whitespace, or throws ``ASCAppIDError/missing`` when nothing
    /// is left.
    public static func require(_ value: String) throws -> String {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw ASCAppIDError.missing
        }
        return trimmed
    }
}
