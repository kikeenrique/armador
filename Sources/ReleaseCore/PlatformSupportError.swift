//
//  PlatformSupportError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A command asked to work on a platform it does not support: watchOS or tvOS, which armador tests and
/// builds but never archives, exports, uploads or runs on its own.
public struct PlatformSupportError: Error, Equatable, CustomStringConvertible {
    /// The platform refused.
    public let platform: Platform
    /// The command (or option) that refused it, as the user typed it: `archive`, `--platforms`.
    public let command: String

    public var description: String {
        let refusal = "\(platform.rawValue) is a test-and-build platform; \(command) does not support it"
        return reason.map { "\(refusal) (\($0))" } ?? refusal
    }

    /// Why the platform is only tested and built; nil for a releasable one, which is never refused.
    private var reason: String? {
        switch platform {
        case .watchOS:
            "a watch app ships inside its iOS app"
        case .tvOS:
            "armador only builds and tests a tvOS app"
        case .iOS,
             .macOS,
             .visionOS:
            nil
        }
    }

    public init(platform: Platform, command: String) {
        self.platform = platform
        self.command = command
    }
}
