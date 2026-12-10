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
/// developer's from the environment or the developer's own `config.toml` (``DeveloperConfig``).
enum ReleaseConfig {
    /// The scheme a release archives: the default scheme.
    static var scheme: String {
        AppIdentity.name
    }

    /// Signing team, with no default: a team identifier is account-specific and never lives in the repo
    /// (the shared way of working, § Working agreements). `DEVELOPMENT_TEAM` (CI's variables, or the
    /// untracked `.env.local`) wins over the developer's `config.toml`; with neither, the command stops
    /// here, before anything is archived or exported (``SigningTeam``).
    static func teamID() throws -> String {
        let environment = ProcessInfo.processInfo.environment
        do {
            return try SigningTeam.resolve(environment: environment)
        } catch {
            guard let team = try developerSettings(environment: environment).team else {
                throw ValidationError(error.description)
            }
            return team
        }
    }

    /// The Swift header's copyright: the app's Tuist `organizationName` (the gathered facts, so a missing
    /// or stale `build/armador.json` stops here), else the developer's `config.toml`.
    static func copyright() throws -> CodeStyleCopyright {
        let context = try FactsAccess.require()
        return try CodeStyleCopyright.from(developerSettings(organizationName: context.organizationName))
    }

    /// The developer's settings: the environment over `$XDG_CONFIG_HOME/armador/config.toml` (no file
    /// is no error: CI has none), and the app's Tuist `organizationName` for the copyright owner.
    static func developerSettings(environment: [String: String] = ProcessInfo.processInfo.environment,
                                  organizationName: String? = nil) throws -> DeveloperSettings {
        let path = DeveloperConfig.path(environment: environment)
        let text = path.flatMap { try? String(contentsOfFile: $0, encoding: .utf8) }
        do {
            return try DeveloperConfig.resolve(environment: environment, fileText: text,
                                               organizationName: organizationName)
        } catch {
            throw ValidationError(error.message(file: path ?? "config.toml"))
        }
    }

    /// The App Store Connect credentials: the `ASC_*` variables, else the developer's `config.toml`, else
    /// the Fastlane-shaped JSON (`ASCCredentials`). A broken developer file stops the command with its
    /// message; no file is no key.
    static func ascCredentials(environment: [String: String] = ProcessInfo.processInfo.environment) throws
        -> ASCCredentials {
        let path = DeveloperConfig.path(environment: environment)
        let key: ASCDeveloperKey?
        if let path, let text = try? String(contentsOfFile: path, encoding: .utf8) {
            do {
                key = try DeveloperConfig.ascKey(environment: environment, fileText: text, path: path)
            } catch {
                throw ValidationError(error.message(file: path))
            }
        } else {
            key = nil
        }
        return try ASCCredentials.load(developerKey: key)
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
