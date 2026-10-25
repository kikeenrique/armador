//
//  ReleaseConfig.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// The app and signing facts the release commands need, each overridable from the environment so a
/// one-off run or a fork can retarget without editing code.
enum ReleaseConfig {
    static let scheme = env("RELEASE_SCHEME", default: "ExampleApp")
    /// Signing team, from the environment, with no default: a team identifier is account-specific and
    /// never lives in the repo (AGENTS.md § Working agreements). It comes from the untracked
    /// `.env.local`; an archive without it fails loudly rather than signing as somebody else.
    static let teamID = env("DEVELOPMENT_TEAM", default: "")
    static let workspaceName = "ExampleApp.xcworkspace"
    /// The generated project. Not used to locate a built product: that query names the workspace the
    /// build named (`AppRunFlow`).
    static let projectName = "ExampleApp.xcodeproj"

    /// App Store Connect app id for `status` queries — one record, Universal Purchase across
    /// iOS/macOS/visionOS (ADR-0020). From the environment, with no default: the id is account-specific
    /// and never lives in the repo, so it comes from the untracked `.env.local` or the CI service's
    /// variables; a command that needs it passes it through `ASCAppID.require`, which fails loudly when
    /// it is empty.
    static let appID = env("ASC_APP_ID", default: "")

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

import ArgumentParser

extension Platform: ExpressibleByArgument {
}

extension DistributionType: ExpressibleByArgument {
}
