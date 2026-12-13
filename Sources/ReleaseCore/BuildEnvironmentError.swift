//
//  BuildEnvironmentError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// A `BUILD_ENV` value armador cannot read as `NAME=value` pairs.
public struct BuildEnvironmentError: Error, Equatable, CustomStringConvertible {
    /// The entries that are not `NAME=value` with a non-empty name, in the order they appear.
    public let invalidEntries: [String]

    public var description: String {
        let listed = invalidEntries.map { "'\($0)'" }.joined(separator: ", ")
        return """
        \(BuildEnvironment.variable) must be space-separated NAME=value pairs; \
        not a NAME=value pair: \(listed). Fix it in mise.toml [env].
        """
    }

    public init(invalidEntries: [String]) {
        self.invalidEntries = invalidEntries
    }
}
