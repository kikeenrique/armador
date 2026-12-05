//
//  AppRepository.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import Testing

/// The app repository a few suites read: its test plans, its test-parts file, its Tuist manifests and
/// its `mise.toml`.
///
/// armador's package is its own repository, so no app surrounds these tests. A suite that checks an
/// app's files runs only when `ARMADOR_APP_REPOSITORY` names that app's checkout, and is skipped
/// otherwise; every other suite needs nothing outside the package.
enum AppRepository {
    /// The variable that names the app repository's root directory.
    static let variable = "ARMADOR_APP_REPOSITORY"

    /// Why a suite that reads the app repository did not run.
    static let skipComment: Comment = "ARMADOR_APP_REPOSITORY is not set, so there is no app repository to read"

    /// The app repository's root, or nil when the variable is unset or empty.
    static let configuredRoot: URL? = {
        guard let path = ProcessInfo.processInfo.environment[variable], !path.isEmpty else {
            return nil
        }
        return URL(fileURLWithPath: path, isDirectory: true)
    }()

    /// Whether an app repository was named.
    static var isAvailable: Bool {
        configuredRoot != nil
    }

    /// The app repository's root. Only read by tests enabled on ``isAvailable``; the fallback names a
    /// directory that does not exist, so a test that reaches it without the condition fails on its
    /// first read instead of reading some unrelated place.
    static var root: URL {
        configuredRoot ?? URL(fileURLWithPath: "/nonexistent-app-repository", isDirectory: true)
    }
}
