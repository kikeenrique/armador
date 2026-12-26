//
//  AppLocator.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// Locates the freshly built `.app` and the bundle id to launch it by.
///
/// Xcode keys `DerivedData/<workspace name>-<hash>` off the container's path, so a query naming another
/// container answers from another, usually stale, directory and installs an old `.app`. The query
/// therefore takes the very ``BuildInvocation`` that built.
public enum AppLocator {
    /// Arguments for `xcodebuild -showBuildSettings` against the same container, scheme, destination,
    /// configuration and typed build settings `invocation` built — never a `-project` query, which hashes
    /// to a different DerivedData directory. The configuration and the settings pick the products folder
    /// a variant built into. The signing arguments stay out: they move no folder, and
    /// `-allowProvisioningUpdates` would let a read-only query reach the developer account.
    public static func showBuildSettingsArguments(for invocation: BuildInvocation) -> [String] {
        [
            "-showBuildSettings",
            "-workspace", invocation.workspace.path,
            "-scheme", invocation.scheme,
            "-destination", invocation.destination
        ]
            + invocation.configurationArguments
            + invocation.buildSettings
    }

    /// The first `BUILT_PRODUCTS_DIR = …` value in `-showBuildSettings` output.
    public static func builtProductsDir(fromBuildSettings output: String) -> String? {
        for line in output.split(separator: "\n") {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("BUILT_PRODUCTS_DIR = ") {
                return String(trimmed.dropFirst("BUILT_PRODUCTS_DIR = ".count))
            }
        }
        return nil
    }

    /// The path of the `.app` a build of `scheme` made, from its `-showBuildSettings` output: the products
    /// folder and the `FULL_PRODUCT_NAME` of one target's block, since a target, its product and its scheme
    /// may each have a name of their own. `FULL_PRODUCT_NAME` is the file's name, extension included, for
    /// every kind of product; `WRAPPER_NAME` exists only for a bundle.
    ///
    /// The block is that of the app target named `target`; without one, that of the app named
    /// `<scheme>.app`, else that of the only app. Settings that settle on no app give `<scheme>.app`.
    public static func builtAppPath(fromBuildSettings output: String,
                                    scheme: String,
                                    target: String?) throws(AppLocatorError) -> String {
        let schemeApp = "\(scheme).app"
        let apps = TargetBuildSettings.parse(output).filter { $0["FULL_PRODUCT_NAME"]?.hasSuffix(".app") == true }
        let app = apps.first { $0.target == target }
            ?? apps.first { $0["FULL_PRODUCT_NAME"] == schemeApp }
            ?? (apps.count == 1 ? apps.first : nil)
        guard let directory = app?["BUILT_PRODUCTS_DIR"] ?? builtProductsDir(fromBuildSettings: output) else {
            throw .noBuiltProductsDir
        }
        return "\(directory)/\(app?["FULL_PRODUCT_NAME"] ?? schemeApp)"
    }

    /// The name of the app target to launch from `scheme` on `platform`: the one whose bundle id is
    /// `bundleIdentifier`, else the only one there is. Nil when the scheme builds none for the platform, or
    /// several with nothing to tell them apart.
    public static func appTarget(ofScheme scheme: String,
                                 platform: Platform,
                                 bundleIdentifier: String?,
                                 in facts: GatheredFacts) -> String? {
        let apps = facts.apps(ofScheme: scheme, platform: platform)
        if let bundleIdentifier, let named = apps.first(where: { $0.bundleId == bundleIdentifier }) {
            return named.name
        }
        return apps.count == 1 ? apps.first?.name : nil
    }

    /// The bundle id to launch: an explicit value wins, else that of the one app `scheme` builds for
    /// `platform`, from the gathered facts. A scheme that builds no such app, or several under different
    /// bundle ids, needs an explicit one: a launch takes one app, and picking it by order would launch the
    /// wrong one in silence.
    public static func bundleIdentifier(forScheme scheme: String,
                                        platform: Platform,
                                        explicit: String?,
                                        in facts: GatheredFacts) throws(AppLocatorError) -> String {
        if let explicit, !explicit.isEmpty {
            return explicit
        }
        let apps = facts.apps(ofScheme: scheme, platform: platform)
        let identifiers = GatheredFacts.unique(apps.compactMap(\.bundleId).filter { !$0.isEmpty })
        guard let identifier = identifiers.first else {
            throw .noBundleIdentifier(scheme: scheme, platform: platform)
        }
        guard identifiers.count == 1 else {
            throw .severalBundleIdentifiers(scheme: scheme, platform: platform, identifiers: identifiers)
        }
        return identifier
    }
}
