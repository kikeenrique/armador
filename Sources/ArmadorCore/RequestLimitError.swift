//
//  RequestLimitError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A request App Store Connect answered 429: the API key has used up its requests for now.
public struct RequestLimitError: Error, Equatable, CustomStringConvertible {
    /// How many seconds the answer says to wait; nil when it does not say.
    public let retryAfter: Int?

    public var description: String {
        "App Store Connect answered 429: the API key's request limit is reached"
    }

    /// - Parameter retryAfterHeader: The answer's `Retry-After` header, whose form in seconds is read.
    public init(retryAfterHeader: String?) {
        retryAfter = retryAfterHeader.flatMap(Int.init).flatMap { $0 >= 0 ? $0 : nil }
    }
}
