//
//  ReleaseConfig.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import ArmadorCore
import Foundation
import ReleaseCore

/// The app and signing facts the release commands need: the app's from the gathered facts, the
/// developer's from the environment, else the developer's armador file (`DeveloperConfig`).
enum ReleaseConfig {
    /// The scheme a release archives: the default scheme.
    static var scheme: String {
        AppIdentity.name
    }

    /// The generated project. Not used to locate a built product: that query names the workspace the
    /// build named (`AppRunFlow`).
    static var projectName: String {
        AppIdentity.projectName
    }

    /// App Store Connect app id override for `status` queries — one record, Universal Purchase across
    /// iOS/macOS/visionOS (ADR-0002). From the environment, with no default: the id is account-specific
    /// and never lives in the repo, so when set it comes from the untracked `.env.local` or the CI
    /// service's variables. Empty means "look the app up by ``bundleID``" (`ASCAppResolution`).
    static let appID = env("ASC_APP_ID", default: "")

    /// The bundle id of the app the default scheme builds, from the gathered facts; `status` finds the
    /// app by it when ``appID`` is unset.
    static var bundleID: String {
        AppIdentity.bundleIdentifier ?? ""
    }

    /// Marketing MICRO counter default (ADR-0002).
    static let defaultMicro = 100

    /// Signing team, with no default: a team identifier is account-specific and never lives in the repo
    /// (the shared way of working, § Working agreements). It is `DEVELOPMENT_TEAM`, else the app's table
    /// of the developer's armador file, else its `[general]` table; unset, the command stops here, before
    /// anything is archived or exported (`SigningTeamError`).
    static func teamID() throws -> String {
        let environment = ProcessInfo.processInfo.environment
        let file = try developerFile(environment: environment).file
        do {
            return try DeveloperConfig.team(environment: environment, file: file, app: AppIdentity.name)
        } catch {
            throw ValidationError(error.description)
        }
    }

    /// The Swift header's copyright, from the environment, the developer's armador file and the app's
    /// Tuist `organizationName` (the gathered facts, so a missing or stale `build/armador.json` stops
    /// here; `CodeStyleCopyright`).
    static func copyright() throws -> CodeStyleCopyright {
        let context = try FactsAccess.require()
        let environment = ProcessInfo.processInfo.environment
        return try CodeStyleCopyright.resolve(organizationName: context.organizationName,
                                              environment: environment,
                                              file: developerFile(environment: environment).file,
                                              app: context.name)
    }

    /// What `code-style-headers`, `code-style-fix` and `code-style-check` read when no path is given, in the
    /// repository at `root`: a Swift package's targets and manifest, or an app's default paths, the packages
    /// nested at its first level and any target's source folder outside both, each only when it exists. Also
    /// the nested packages, for the header formatter.
    static func codeStyleSurface(root: URL,
                                 manifests: TuistManifestPaths,
                                 package: GatheredPackage?) throws -> (defaults: [String], nestedPackages: [String]) {
        guard let package else {
            let nested = NestedPackages.folders(root: root, tuistFolder: manifests.tuistFolderPath)
            let defaults = CodeStyleFixInvocation.defaultPaths(manifests: manifests) + nested
            let sourceFolders = try FactsAccess.facts().projects.flatMap(\.targets).flatMap(\.sourceFolders)
            let all = defaults + CodeStyleFixInvocation.foldersOutside(defaults, among: sourceFolders)
            return (CodeStyleHeaders.presentDefaultPaths(all, root: root), nested)
        }
        return (CodeStyleHeaders.presentDefaultPaths(package.codeStyleDefaultPaths, root: root), [])
    }

    /// SwiftFormat's arguments over `paths` in the repository at `root`, which `code-style-fix` runs and
    /// `code-style-check` runs as a check: the shared settings, then the root `.swift-format` when there is
    /// one.
    static func swiftFormatArguments(paths: [String],
                                     root: URL,
                                     manifests: TuistManifestPaths,
                                     package: GatheredPackage?) -> [String] {
        let appConfiguration = root.appendingPathComponent(CodeStyleFixInvocation.appSwiftFormatConfiguration)
        let appConfigurationExists = FileManager.default.fileExists(atPath: appConfiguration.path)
        return package == nil
            ? CodeStyleFixInvocation.swiftFormatArguments(paths: paths,
                                                          tuistFolder: manifests.tuistFolderPath,
                                                          appConfigurationExists: appConfigurationExists)
            : CodeStyleFixInvocation.packageSwiftFormatArguments(paths: paths,
                                                                 appConfigurationExists: appConfigurationExists)
    }

    /// The Swift header formatter for the repository at `root` whose manifests sit at `manifests`: the
    /// app's name and modules folder from the gathered facts, the ``copyright()``, and the repository's
    /// licence file (`CodeStyleLicence`).
    static func headerFormatter(root: URL,
                                manifests: TuistManifestPaths,
                                package: GatheredPackage? = nil,
                                nestedPackages: [String] = []) throws -> CodeStyleHeaderFormatter {
        let context = try FactsAccess.require()
        return try CodeStyleHeaderFormatter(currentYear: CodeStyleHeaders.currentYear(),
                                            copyright: copyright(),
                                            appName: context.name,
                                            licence: CodeStyleLicence.read(root: root),
                                            manifests: manifests,
                                            modulesDirectory: context.modulesDirectory,
                                            package: package,
                                            nestedPackages: nestedPackages)
    }

    /// The developer's armador file in `environment`: its path (nil when neither `XDG_CONFIG_HOME` nor
    /// `HOME` is set) and its contents (nil when it does not exist, as on CI). A file that does not read
    /// stops the command with the message naming its line.
    static func developerFile(environment: [String: String]) throws -> (path: String?, file: DeveloperConfigFile?) {
        guard let path = DeveloperConfig.path(environment: environment),
              FileManager.default.fileExists(atPath: path) else {
            return (DeveloperConfig.path(environment: environment), nil)
        }
        do {
            let text = try String(contentsOfFile: path, encoding: .utf8)
            return try (path, DeveloperConfigFile(text: text))
        } catch let error as DeveloperConfigError {
            try CheckFailure.stop([error.message(file: path)])
        } catch {
            try CheckFailure.stop(["\(path): \(error.localizedDescription)"])
        }
    }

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
