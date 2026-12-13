//
//  SigningTeam.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The team every archive and export signs with, from `DEVELOPMENT_TEAM`.
///
/// A team identifier is account-specific, so it has no default and never lives in a tracked file. An
/// unset one stops `archive`, `export` and `release-all` before they start: an archive given an empty
/// team fails minutes later inside xcodebuild, or signs in a way nobody asked for.
public enum SigningTeam {
    /// The variable that holds the team identifier.
    public static let variable = "DEVELOPMENT_TEAM"

    /// The team `environment` names, trimmed. Unset, empty or whitespace-only throws
    /// ``SigningTeamError``.
    public static func resolve(environment: [String: String]) throws(SigningTeamError) -> String {
        guard let value = environment[variable]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            throw SigningTeamError()
        }
        return value
    }
}
