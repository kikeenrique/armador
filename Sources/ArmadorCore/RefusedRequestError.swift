//
//  RefusedRequestError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// `armador game-center --apply` was about to send a request it is not made of.
public struct RefusedRequestError: Error, Equatable, CustomStringConvertible {
    /// The HTTP method of the request that was not sent.
    public let method: String
    /// Where it would have gone.
    public let target: String

    public var description: String {
        "a \(method) request to \(target) was refused: this command never sends one"
    }

    public init(method: String, target: String) {
        self.method = method
        self.target = target
    }
}
