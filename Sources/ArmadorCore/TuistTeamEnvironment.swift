//
//  TuistTeamEnvironment.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The variable that hands the signing team to an app's Tuist manifests.
///
/// Tuist evaluates manifests in a process of its own and shows them only the variables prefixed
/// `TUIST_`, so the team ``DeveloperConfig`` resolves from `DEVELOPMENT_TEAM` or the developer's file
/// reaches them only when armador sets `TUIST_DEVELOPMENT_TEAM` for each `tuist` it starts.
public enum TuistTeamEnvironment {
    /// The variable the manifests read (`Environment.developmentTeam`).
    public static let variable = "TUIST_DEVELOPMENT_TEAM"

    /// The variables a `tuist` launch adds for the app named `app` (nil: no name known, so only
    /// `[general]` applies): nothing when `environment` already holds `TUIST_DEVELOPMENT_TEAM` not blank,
    /// so an app or a CI service that sets it keeps its value; nothing when no team resolves, since
    /// package work and lanes that sign nothing need none; else the variable set to the resolved team.
    public static func additions(environment: [String: String],
                                 file: DeveloperConfigFile?,
                                 app: String?) -> [String: String] {
        if let current = environment[variable], !current.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return [:]
        }
        guard let team = DeveloperConfig.resolve(.team, environment: environment, file: file, app: app) else {
            return [:]
        }
        return [variable: team.value]
    }

    /// ``additions(environment:file:app:)`` with the developer's file as its text (nil: no file); a text
    /// that does not parse throws its ``DeveloperConfigError``.
    public static func additions(environment: [String: String],
                                 fileText: String?,
                                 app: String?) throws(DeveloperConfigError) -> [String: String] {
        let file = try fileText.map { text throws(DeveloperConfigError) in try DeveloperConfigFile(text: text) }
        return additions(environment: environment, file: file, app: app)
    }
}
