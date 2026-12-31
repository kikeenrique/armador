//
//  GameCenterBundleLocatorError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The repository does not hold exactly one `.gamekit` bundle, so the one to compare has to be named.
public struct GameCenterBundleLocatorError: Error, Equatable, CustomStringConvertible {
    /// The bundles found, repository-relative.
    public let found: [String]

    public var description: String {
        found.isEmpty
            ? "no .gamekit bundle found in the repository; name one with --bundle <path>"
            : "\(found.count) .gamekit bundles found; name one with --bundle <path>:\n"
            + found.map { "  \($0)" }.joined(separator: "\n")
    }

    public init(found: [String]) {
        self.found = found
    }
}
