//
//  TestBuildModeError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  Why a command line's `--build-for-testing` / `--without-building` / `--test-products` combination
//  names no valid ``TestBuildMode`` — the text `armador test` fails its validation with.
//

import Foundation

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
