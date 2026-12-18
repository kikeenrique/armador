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

    /// Resolve the bundle id to launch: an explicit value wins, else the bundle id of the app `scheme`
    /// builds, from the gathered facts. A scheme that builds no app needs an explicit bundle id.
    public static func bundleIdentifier(forScheme scheme: String,
                                        explicit: String?,
                                        context: AppContext = AppContextStore.current) throws -> String {
        if let explicit, !explicit.isEmpty {
            return explicit
        }
        if let value = context.schemeBundleIdentifiers[scheme], !value.isEmpty {
            return value
        }
        throw AppLocatorError.noBundleIdentifier(scheme: scheme)
    }
}
