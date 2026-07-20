//
//  AppLocator.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Locates the freshly-built .app (from mise/lib/xcode-common.sh `xc_app_path`): resolved from the
//  SAME container `tuist xcodebuild build` builds — the generated **project**, NOT the workspace.
//  Their DerivedData differ, so querying `-workspace` returns a stale path and the install picks up an
//  old .app ("edits didn't take"; root-caused 2026-06-29 — see documentation/reference/gotchas.md).
//  Also resolves the launch bundle id from the mise `[env]` single source of truth
//  (APP_BUNDLE_ID / EXAMPLE_3D_BUNDLE_ID). Parsing/mapping is pure and unit-testable.
//

import Foundation

public enum AppLocatorError: Error, CustomStringConvertible, Equatable {
    case noBuiltProductsDir
    case noBundleIdentifier(scheme: String)

    public var description: String {
        switch self {
        case .noBuiltProductsDir:
            "xcodebuild -showBuildSettings returned no BUILT_PRODUCTS_DIR"
        case let .noBundleIdentifier(scheme):
            """
            no bundle id known for scheme '\(scheme)' — pass --bundle-id \
            (APP_BUNDLE_ID / EXAMPLE_3D_BUNDLE_ID cover ExampleApp / FeatureSample3DExample)
            """
        }
    }
}

public enum AppLocator {
    /// Arguments for `xcodebuild -showBuildSettings` against the PROJECT container (see header).
    public static func showBuildSettingsArguments(project: String, scheme: String, destination: String) -> [String] {
        [
            "-showBuildSettings",
            "-project", project,
            "-scheme", scheme,
            "-destination", destination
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
