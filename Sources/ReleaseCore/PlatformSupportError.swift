//
//  PlatformSupportError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A command asked to work on a platform it does not support: watchOS, which armador only tests and
/// builds, or tvOS, which it also releases but does not run or capture.
public struct PlatformSupportError: Error, Equatable, CustomStringConvertible {
    /// The platform refused.
    public let platform: Platform
    /// The command (or option) that refused it, as the user typed it: `archive`, `--platforms`.
    public let command: String

    public var description: String {
        switch platform {
        case .watchOS:
            "watchos is a test-and-build platform; \(command) does not support it (a watch app ships inside its iOS app)"
        case .tvOS:
            "\(command) does not support tvos (armador builds, tests and releases a tvOS app, and does not run or capture it)"
        case .iOS,
             .macOS,
             .visionOS:
            // Every command supports these, so none refuses one.
            "\(command) does not support \(platform.rawValue)"
        }
    }

    public init(platform: Platform, command: String) {
        self.platform = platform
        self.command = command
    }
}
