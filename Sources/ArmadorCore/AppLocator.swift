//
//  AppLocator.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore

/// Locates the freshly built `.app` and the bundle id to launch it by.
///
/// Xcode keys `DerivedData/<workspace name>-<hash>` off the container's path, so a query naming another
/// container answers from another, usually stale, directory and installs an old `.app`. The query
/// therefore takes the very ``BuildInvocation`` that built.
public enum AppLocator {
    /// Arguments for `xcodebuild -showBuildSettings` against the same container, scheme and
    /// destination `invocation` built — never a `-project` query, which hashes to a different
    /// DerivedData directory.
    public static func showBuildSettingsArguments(for invocation: BuildInvocation) -> [String] {
        [
            "-showBuildSettings",
            "-workspace", invocation.workspace.path,
            "-scheme", invocation.scheme,
            "-destination", invocation.destination
        ]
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

    /// The prefix of the mise `[env]` variable that holds the launch bundle id of a scheme other than
    /// the app's: `BUNDLE_ID_<scheme>`.
    public static let schemeBundleIdentifierVariablePrefix = "BUNDLE_ID_"

    /// The mise `[env]` variable holding a scheme's launch bundle id: `APP_BUNDLE_ID` for the app's
    /// own scheme, `BUNDLE_ID_<scheme>` for any other (an example app, say). A scheme whose variable
    /// is unset needs an explicit bundle id.
    public static func bundleIdentifierVariable(forScheme scheme: String,
                                                appName: String = AppIdentity.name) -> String {
        scheme == appName
            ? AppIdentity.bundleIdentifierVariable
            : schemeBundleIdentifierVariablePrefix + scheme
    }

    /// Resolve the bundle id to launch: an explicit value wins, else the scheme's mise `[env]` variable.
    public static func bundleIdentifier(forScheme scheme: String,
                                        explicit: String?,
                                        environment: [String: String]) throws -> String {
        if let explicit, !explicit.isEmpty {
            return explicit
        }
        let variable = bundleIdentifierVariable(forScheme: scheme,
                                                appName: AppIdentity.name(environment: environment))
        if let value = environment[variable], !value.isEmpty {
            return value
        }
        throw AppLocatorError.noBundleIdentifier(scheme: scheme)
    }
}
