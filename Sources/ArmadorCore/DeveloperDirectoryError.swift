//
//  DeveloperDirectoryError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Why ``DeveloperDirectory/required(environment:fileExists:)`` could not name the Xcode this run
/// belongs to.
///
/// Both cases point at the ONE place the version is pinned. armador chooses no Xcode and has no
/// fallback to offer, so the message says where the value comes from rather than how to override it.
public enum DeveloperDirectoryError: Error, CustomStringConvertible, Equatable {
    /// `DEVELOPER_DIR` is missing or empty — either "this was run outside `mise`", or a checkout
    /// whose `.env.local` has not been written yet because `mise install` has not run in it.
    case notSet

    /// It names a path with no `usr/bin/xcodebuild` under it, so it is not a toolchain: a stale
    /// exported value, or a pin naming an Xcode that has since been removed.
    case notADeveloperDirectory(path: String, probedPath: String)

    /// The one sentence every "wrong or missing Xcode" message ends with.
    static let thePinIsTheContract = """
    The branch pins the Xcode in mise.toml [env] XCODE_VERSION and derives everything from it; \
    `xcode-select` is a contract nowhere.
    """

    public var description: String {
        switch self {
        case .notSet:
            """
            \(DeveloperDirectory.variableName) is not set — run `mise install`, whose postinstall \
            hook writes it into .env.local via `armador xcode-pin`, and run armador under \
            `mise run` / `mise exec` so that file is loaded. \(Self.thePinIsTheContract)
            """
        case let .notADeveloperDirectory(path, probedPath):
            """
            \(DeveloperDirectory.variableName) names \(path), which is not an Xcode developer \
            directory (no \(probedPath)). \(Self.thePinIsTheContract)
            """
        }
    }
}
