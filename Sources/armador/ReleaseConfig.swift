//
//  ReleaseConfig.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// The app and signing facts the release commands need: the app's from the gathered facts, the
/// developer's from the environment.
enum ReleaseConfig {
    /// The scheme a release archives: the default scheme.
    static var scheme: String {
        AppIdentity.name
    }

    /// Signing team, with no default: a team identifier is account-specific and never lives in the repo
    /// (the shared way of working, § Working agreements). It is `DEVELOPMENT_TEAM`, from CI's variables or
    /// the developer's own mise configuration; unset, the command stops here, before anything is archived or
    /// exported (``SigningTeam``).
    static func teamID() throws -> String {
        do {
            return try SigningTeam.resolve(environment: ProcessInfo.processInfo.environment)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// The Swift header's copyright: the app's Tuist `organizationName` (the gathered facts, so a missing
    /// or stale `build/armador.json` stops here), else `COPYRIGHT_OWNER` (``CodeStyleCopyright``).
    static func copyright() throws -> CodeStyleCopyright {
        let context = try FactsAccess.require()
        return try CodeStyleCopyright.resolve(organizationName: context.organizationName,
                                              environment: ProcessInfo.processInfo.environment)
    }

    /// The generated project. Not used to locate a built product: that query names the workspace the
    /// build named (`AppRunFlow`).
    static var projectName: String {
        AppIdentity.projectName
    }

    /// App Store Connect app id override for `status` queries — one record, Universal Purchase across
    /// iOS/macOS/visionOS (ADR-0020). From the environment, with no default: the id is account-specific
    /// and never lives in the repo, so when set it comes from the untracked `.env.local` or the CI
    /// service's variables. Empty means "look the app up by ``bundleID``" (`ASCAppResolution`).
    static let appID = env("ASC_APP_ID", default: "")

    /// The bundle id of the app the default scheme builds, from the gathered facts; `status` finds the
    /// app by it when ``appID`` is unset.
    static var bundleID: String {
        AppIdentity.bundleIdentifier ?? ""
    }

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
