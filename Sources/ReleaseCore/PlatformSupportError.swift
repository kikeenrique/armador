//
//  PlatformSupportError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A command asked to work on a platform it does not support: watchOS, which armador tests and builds
/// but never archives, exports, uploads or runs on its own.
public struct PlatformSupportError: Error, Equatable, CustomStringConvertible {
    /// The platform refused.
    public let platform: Platform
    /// The command (or option) that refused it, as the user typed it: `archive`, `--platforms`.
    public let command: String

    public var description: String {
        """
        \(platform.rawValue) is a test-and-build platform; \(command) does not support it \
        (a watch app ships inside its iOS app)
        """
    }

    public init(platform: Platform, command: String) {
        self.platform = platform
        self.command = command
    }
}
