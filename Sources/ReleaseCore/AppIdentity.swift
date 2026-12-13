//
//  AppIdentity.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The app armador works for, read from the gathered facts (``AppContextStore``, `build/armador.json`).
///
/// armador carries no app's name: every workspace, project, scheme, artifact and folder name that
/// used to be a literal derives from ``name``, the default scheme's name (the workspace's, else the
/// project's); the names below follow the conventions of a Tuist project of that name.
public enum AppIdentity {
    /// The name used when no gathered file is loaded, so that a command which needs no app (and the
    /// package's own tests) still runs.
    public static let placeholderName = AppContext.placeholder.name
    /// The bundle identifier prefix used when the default scheme builds no app with a bundle id.
    public static let placeholderBundleIdentifierPrefix = "com.example."
    /// The app's module name used when the default scheme builds no app target.
    public static let defaultModuleName = AppContext.placeholder.appModule

    /// The app's own module in this process: the app target the default scheme builds.
    public static var moduleName: String {
        AppContextStore.current.appModule
    }

    /// The app's name in this process: the default scheme.
    public static var name: String {
        AppContextStore.current.name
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

    /// The prefix of the build settings that scope DocC flags per target, `<NAME>_DOCC_`.
    public static var doccSettingPrefix: String {
        name.uppercased() + "_DOCC_"
    }

    /// The bundle identifier of the app the default scheme builds, nil when it builds none.
    public static var bundleIdentifier: String? {
        let context = AppContextStore.current
        return context.schemeBundleIdentifiers[context.name]
    }

    /// The app's bundle identifier up to and including its last dot (`com.example.` for
    /// `com.example.App`), else ``placeholderBundleIdentifierPrefix``.
    public static var bundleIdentifierPrefix: String {
        bundleIdentifierPrefix(of: bundleIdentifier)
    }

    /// The app module's UI-test target, `<module>UITests`.
    public static func uiTestsTarget(module: String = moduleName) -> String {
        module + "UITests"
    }

    /// The prefix of `identifier`: up to and including its last dot; the placeholder for nil, a name
    /// with no dot or one that starts with its only dot.
    public static func bundleIdentifierPrefix(of identifier: String?) -> String {
        guard let identifier,
              let lastDot = identifier.lastIndex(of: "."),
              lastDot != identifier.startIndex else {
            return placeholderBundleIdentifierPrefix
        }
        return String(identifier[...lastDot])
    }
}
