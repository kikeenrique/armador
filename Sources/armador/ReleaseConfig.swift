//
//  ReleaseConfig.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  App/signing facts (single source of truth: mise.toml `[env]` + Project.swift). Overridable via the
//  environment so a one-off run or a fork can retarget without editing code.
//

import Foundation
import ReleaseCore

enum ReleaseConfig {
    static let scheme = env("RELEASE_SCHEME", default: "ExampleApp")
    /// Signing team, from the environment. No default: a team identifier is account-specific and
    /// must not live in the repo (AGENTS.md § Working agreements, *No machine-local or
    /// account-specific values in the repo*). Set it in
    /// the untracked `mise.local.toml`; an archive without it fails loudly rather than signing as
    /// somebody else.
    static let teamID = env("DEVELOPMENT_TEAM", default: "")
    static let workspaceName = "ExampleApp.xcworkspace"
    /// The generated PROJECT container. No longer used to locate a built product: an app-path query
    /// must name the container the build itself named, and the build pins `workspaceName` on every
    /// platform (P83 — `AppRunFlow`, reference/gotchas.md).
    static let projectName = "ExampleApp.xcodeproj"

    /// App Store Connect app id (Apple ID) for `status` queries — one record, Universal Purchase across
    /// iOS/macOS/visionOS (ADR-0020 § ASC prerequisite).
    static let appID = env("ASC_APP_ID", default: "1584551312")

    /// Marketing MICRO counter default (ADR-0020 facet c: starts at 100).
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
