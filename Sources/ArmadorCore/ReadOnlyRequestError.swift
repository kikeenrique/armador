//
//  ReadOnlyRequestError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A command that only reads was about to send a request that could write.
public struct ReadOnlyRequestError: Error, Equatable, CustomStringConvertible {
    /// The HTTP method of the request that was not sent.
    public let method: String

    public var description: String {
        "a \(method) request was refused: this command only reads"
    }

    public init(method: String) {
        self.method = method
    }
}
