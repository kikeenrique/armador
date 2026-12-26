//
//  PlatformArgumentError.swift
//  Armador · ReleaseCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A platform argument that names no platform. The description follows the sentence in which
/// ArgumentParser quotes what was typed, so it only says what the command takes.
public struct PlatformArgumentError: Error, Equatable, CustomStringConvertible {
    /// The command the argument was typed for.
    public let command: PlatformCommand

    public var description: String {
        "\(command.rawValue) takes \(command.platforms.map(\.rawValue).joined(separator: ", "))"
    }

    public init(command: PlatformCommand) {
        self.command = command
    }
}
