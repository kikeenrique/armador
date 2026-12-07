//
//  AppIdentity.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The app armador works for, read from the environment the app's `mise.toml` `[env]` exports.
///
/// armador carries no app's name: every workspace, project, scheme, artifact and folder name that
/// used to be a literal derives from ``name``. An app sets `APP_NAME` once; the names below follow
/// the conventions of a Tuist project of that name.
public enum AppIdentity {
    /// The variable that names the app.
    public static let nameVariable = "APP_NAME"
    /// The variable that holds the app's bundle identifier.
    public static let bundleIdentifierVariable = "APP_BUNDLE_ID"
    /// The variable that names the scheme a native macOS test run uses by default.
    public static let macOSTestSchemeVariable = "TEST_SCHEME_MACOS"
    /// The name used when `APP_NAME` is unset, so that a command which needs no app (and the package's
    /// own tests) still runs. `armador machine` reports the unset variable.
    public static let placeholderName = "ExampleApp"
    /// The bundle identifier prefix used when `APP_BUNDLE_ID` is unset.
    public static let placeholderBundleIdentifierPrefix = "com.example."
    /// The variable that names the app's own module, the one whose scheme and product carry `APP_NAME`.
    public static let moduleVariable = "APP_MODULE"
    /// The app's module name used when `APP_MODULE` is unset or blank.
    public static let defaultModuleName = "Application"

    /// The app's module name in this process: `APP_MODULE`, else ``defaultModuleName``.
    public static let moduleName = moduleName(environment: ProcessInfo.processInfo.environment)

    /// The app's module name in `environment`: `APP_MODULE` when set and not blank (trimmed), else
    /// ``defaultModuleName``.
    public static func moduleName(environment: [String: String]) -> String {
        guard let value = environment[moduleVariable]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return defaultModuleName
        }
        return value
    }

    /// The app module's UI-test target, `<module>UITests`.
    public static func uiTestsTarget(module: String = moduleName) -> String {
        module + "UITests"
    }

    /// The app's name in this process: `APP_NAME`, else ``placeholderName``.
    public static let name = name(environment: ProcessInfo.processInfo.environment)

    /// The app's name in `environment`: `APP_NAME` when set and not blank, else ``placeholderName``.
    public static func name(environment: [String: String]) -> String {
        guard let value = environment[nameVariable]?.trimmingCharacters(in: .whitespacesAndNewlines),
              !value.isEmpty else {
            return placeholderName
        }
        return value
    }

    /// Whether `environment` names the app.
    public static func isConfigured(environment: [String: String]) -> Bool {
        guard let value = environment[nameVariable] else {
            return false
        }
        return !value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    /// The generated workspace, `<name>.xcworkspace`.
    public static var workspaceName: String {
        name + ".xcworkspace"
    }

    /// The generated project, `<name>.xcodeproj`.
    public static var projectName: String {
        name + ".xcodeproj"
    }

    /// The scheme Tuist generates for the whole workspace, `<name>-Workspace`.
    public static var workspaceScheme: String {
        name + "-Workspace"
    }

    /// The scheme that holds the test plans, `<name>-Tests`.
    public static var testsScheme: String {
        name + "-Tests"
    }

    /// The scheme a native macOS test run uses when none is typed: `TEST_SCHEME_MACOS`, else the
    /// workspace scheme.
    public static var macOSTestScheme: String {
        macOSTestScheme(environment: ProcessInfo.processInfo.environment)
    }

    /// The macOS default test scheme in `environment`.
    public static func macOSTestScheme(environment: [String: String]) -> String {
        guard let value = environment[macOSTestSchemeVariable], !value.isEmpty else {
            return name(environment: environment) + "-Workspace"
        }
        return value
    }

    /// The prefix of the build settings that scope DocC flags per target, `<NAME>_DOCC_`.
    public static var doccSettingPrefix: String {
        name.uppercased() + "_DOCC_"
    }

    /// The app's bundle identifier up to and including its last dot (`com.example.` for
    /// `com.example.App`): `APP_BUNDLE_ID` without its last component, else
    /// ``placeholderBundleIdentifierPrefix``.
    public static var bundleIdentifierPrefix: String {
        bundleIdentifierPrefix(environment: ProcessInfo.processInfo.environment)
    }

    /// The bundle identifier prefix in `environment`.
    public static func bundleIdentifierPrefix(environment: [String: String]) -> String {
        guard let identifier = environment[bundleIdentifierVariable],
              let lastDot = identifier.lastIndex(of: "."),
              lastDot != identifier.startIndex else {
            return placeholderBundleIdentifierPrefix
        }
        return String(identifier[...lastDot])
    }
}
