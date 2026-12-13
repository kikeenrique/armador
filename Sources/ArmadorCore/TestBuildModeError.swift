//
//  TestBuildModeError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Why a command line's `--build-for-testing` / `--without-building` / `--test-products` combination
/// names no valid ``TestBuildMode``.
public struct TestBuildModeError: Error, Equatable, Sendable, CustomStringConvertible {
    /// The message printed when the invocation is rejected.
    public let message: String

    public var description: String {
        message
    }

    public init(_ message: String) {
        self.message = message
    }
}
