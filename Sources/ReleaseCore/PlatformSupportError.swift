//
//  PlatformSupportError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A command asked to work on a platform it does not support: watchOS, which armador only tests and
/// builds; tvOS, whose crashes and logs it does not read; or macOS, which has no simulator.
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
            switch AppRunCommand(rawValue: command) {
            case .crashes:
                "crashes does not support tvos (it needs a crash reader known to find a tvOS simulator's reports)"
            case .simLogs:
                "sim-logs does not support tvos (it needs to know the process name a tvOS app logs under)"
            case .run,
                 .shot,
                 .simPrep,
                 nil:
                // These support tvOS, as every release command does, so none refuses it.
                "\(command) does not support tvos"
            }
        case .macOS:
            // Only a command that works on a simulator refuses macOS.
            "\(command) does not support macos (macOS has no simulator)"
        case .iOS,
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
