//
//  UnconfirmedCreationError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A creation whose answer never came, so that it may or may not have happened.
public struct UnconfirmedCreationError: Error, CustomStringConvertible {
    /// The creation.
    public let request: NamedRequest
    /// The network's failure.
    public let reason: any Error

    /// The creation and the network's failure.
    public var description: String {
        "\(request): \(reason)"
    }

    /// - Parameters:
    ///   - request: The creation.
    ///   - reason: The network's failure.
    public init(request: NamedRequest, reason: any Error) {
        self.request = request
        self.reason = reason
    }
}
