//
//  DeveloperDirectoryError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Why ``DeveloperDirectory/required(environment:fileExists:)`` could not name the Xcode this run
/// belongs to.
///
/// Both cases point at the ONE place the version is pinned. armador chooses no Xcode and has no
/// fallback to offer, so the message says where the value comes from rather than how to override it.
public enum DeveloperDirectoryError: Error, CustomStringConvertible, Equatable {
    /// `DEVELOPER_DIR` is missing or empty — almost always "this was run outside `mise`".
    case notSet

    /// It names a path with no `usr/bin/xcodebuild` under it, so it is not a toolchain: a stale
    /// exported value, or a pin naming an Xcode that has since been removed.
    case notADeveloperDirectory(path: String, probedPath: String)

    /// The one sentence every "wrong or missing Xcode" message ends with — here and in
    /// ``SimulatorHostAppError``.
    static let thePinIsTheContract = """
    The branch pins the Xcode in mise.toml [env] XCODE_VERSION and derives everything from it; \
    `xcode-select` is a contract nowhere.
    """

    public var description: String {
        switch self {
        case .notSet:
            """
            \(DeveloperDirectory.variableName) is not set — armador runs under `mise run` / \
            `mise exec`, which derives it from \(DeveloperDirectory.versionVariableName) in \
            mise.toml [env] (scripts/xcode-locate.sh). \(Self.thePinIsTheContract)
            """
        case let .notADeveloperDirectory(path, probedPath):
            """
            \(DeveloperDirectory.variableName) names \(path), which is not an Xcode developer \
            directory (no \(probedPath)). \(Self.thePinIsTheContract)
            """
        }
    }
}
