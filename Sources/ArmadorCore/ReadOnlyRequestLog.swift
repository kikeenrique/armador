//
//  ReadOnlyRequestLog.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Counts the requests of a command that only reads, and lets no other request through.
public actor ReadOnlyRequestLog {
    /// How many requests were let through.
    public private(set) var count = 0
    /// The HTTP status of the last answer.
    public private(set) var lastStatus: Int?

    public init() {
        // Starts empty.
    }

    /// Counts a request about to be sent; throws a ``ReadOnlyRequestError`` for any method but GET.
    public func admit(method: String?) throws {
        guard method == "GET" else {
            throw ReadOnlyRequestError(method: method ?? "none")
        }
        count += 1
        lastStatus = nil
    }

    /// Records the status of the answer to the last request.
    public func answered(status: Int?) {
        lastStatus = status
    }
}
