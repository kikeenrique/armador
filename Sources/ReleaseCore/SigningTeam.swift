//
//  SigningTeam.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The team every archive and export signs with.
///
/// A team identifier is account-specific, so it has no default and never lives in a tracked file: it
/// comes from the developer's armador file or from this variable, which wins (`DeveloperConfig` in
/// ArmadorCore resolves it). An unset one stops `archive`, `export` and `release-all` before they start:
/// an archive given an empty team fails minutes later inside xcodebuild, or signs in a way nobody asked
/// for.
public enum SigningTeam {
    /// The variable that holds the team identifier, over the developer's armador file.
    public static let variable = "DEVELOPMENT_TEAM"
}
