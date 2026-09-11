//
//  AppLocator.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Locates the freshly-built .app (from mise/lib/xcode-common.sh `xc_app_path`): resolved from the
//  SAME container the build used. Xcode keys a `DerivedData/ExampleApp-<hash>` directory off the
//  container's path, so a query naming a different container answers from a different — usually
//  stale — directory and the install picks up an old .app ("edits didn't take"). The same-container
//  principle was root-caused on 2026-06-29 against a build that named no container and so built the
//  generated project; the container changed when ``BuildInvocation`` started pinning `-workspace` on
//  every platform, and a `-project` query then hashed elsewhere and failed to find the product
//  (P83, 2026-09-07). Hence the query takes the very ``BuildInvocation`` that built: one value
//  object is the single source of truth for the container, and the two cannot drift apart again.
//  Also resolves the launch bundle id from the mise `[env]` single source of truth
//  (APP_BUNDLE_ID / EXAMPLE_3D_BUNDLE_ID). Parsing/mapping is pure and unit-testable.
//

import Foundation

public enum AppLocator {
    /// Arguments for `xcodebuild -showBuildSettings` against the SAME container, scheme and
    /// destination `invocation` built (see header) — never a `-project` query, which hashes to a
    /// different DerivedData directory.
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

    /// The mise `[env]` variable holding a scheme's launch bundle id, for the schemes the run/shot
    /// tasks launch (nil → the caller must pass an explicit bundle id).
    public static func bundleIdentifierVariable(forScheme scheme: String) -> String? {
        switch scheme {
        case "ExampleApp":
            "APP_BUNDLE_ID"
        case "FeatureSample3DExample":
            "EXAMPLE_3D_BUNDLE_ID"
        default:
            nil
        }
    }

    /// Resolve the bundle id to launch: an explicit value wins, else the scheme's mise `[env]` variable.
    public static func bundleIdentifier(forScheme scheme: String,
                                        explicit: String?,
                                        environment: [String: String]) throws -> String {
        if let explicit, !explicit.isEmpty {
            return explicit
        }
        if let variable = bundleIdentifierVariable(forScheme: scheme),
           let value = environment[variable], !value.isEmpty {
            return value
        }
        throw AppLocatorError.noBundleIdentifier(scheme: scheme)
    }
}
