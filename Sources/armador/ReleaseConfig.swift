//
//  ReleaseConfig.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import Foundation
import ReleaseCore

/// The app and signing facts the release commands need, each overridable from the environment so a
/// one-off run or a fork can retarget without editing code.
enum ReleaseConfig {
    static let scheme = env("RELEASE_SCHEME", default: AppIdentity.name)
    /// Signing team, from the environment, with no default: a team identifier is account-specific and
    /// never lives in the repo (the shared way of working, § Working agreements). It comes from the untracked
    /// `.env.local` or the CI service's variables; unset or blank, the command stops here, before
    /// anything is archived or exported (``SigningTeam``).
    static func teamID() throws -> String {
        do {
            return try SigningTeam.resolve(environment: ProcessInfo.processInfo.environment)
        } catch {
            throw ValidationError(error.description)
        }
    }
    /// The generated project. Not used to locate a built product: that query names the workspace the
    /// build named (`AppRunFlow`).
    static let projectName = AppIdentity.projectName

    /// App Store Connect app id override for `status` queries — one record, Universal Purchase across
    /// iOS/macOS/visionOS (ADR-0020). From the environment, with no default: the id is account-specific
    /// and never lives in the repo, so when set it comes from the untracked `.env.local` or the CI
    /// service's variables. Empty means "look the app up by ``bundleID``" (`ASCAppResolution`).
    static let appID = env("ASC_APP_ID", default: "")

    /// The app's bundle id, from `mise.toml` `[env] APP_BUNDLE_ID`; `status` finds the app by it when
    /// ``appID`` is unset.
    static let bundleID = env("APP_BUNDLE_ID", default: "")

    /// Marketing MICRO counter default (ADR-0020).
    static let defaultMicro = 100

    private static func env(_ key: String, default fallback: String) -> String {
        guard let value = ProcessInfo.processInfo.environment[key], !value.isEmpty else {
            return fallback
        }
        return value
    }
}

// MARK: - ArgumentParser bridging for the core enums

extension Platform: ExpressibleByArgument {
}

extension DistributionType: ExpressibleByArgument {
}
