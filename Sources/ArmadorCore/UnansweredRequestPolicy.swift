//
//  UnansweredRequestPolicy.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

// On Linux `URLError`'s module is FoundationNetworking.
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Decides whether a request the network left without an answer is sent again.
public enum UnansweredRequestPolicy {
    /// What to do after a failure.
    public enum Decision: Equatable, Sendable {
        /// Send the same request again after that many seconds.
        case sendAgain(after: Int)
        /// Give up with the failure.
        case stop
        /// Give up, with a creation that may have happened.
        case stopUnconfirmed
    }

    /// The seconds before each repeat of one request; there are no more repeats than pauses.
    public static let pauses = [5, 15, 30]

    /// What to do about `error`, which a request with `method` failed with after `repeats` repeats.
    public static func decision(for method: NamedRequest.Method, after error: any Error, repeats: Int) -> Decision {
        guard failure(error) != nil else {
            return .stop
        }
        switch method {
        case .get,
             .patch,
             .put:
            // Reading twice, setting the same values twice and writing the same bytes to the same place twice
            // leave what doing it once leaves.
            return pauses.indices.contains(repeats) ? .sendAgain(after: pauses[repeats]) : .stop
        case .post:
            return .stopUnconfirmed
        }
    }

    /// What happened to a request that went out and got no answer, in words; nil for any other error.
    ///
    /// Without an internet connection the request does not leave, and one that is off seldom comes back within
    /// the pauses, so that failure stops at once and is told as it is. So do a host that is not found or refuses
    /// the connection and a failed certificate: the same request meets the same fault.
    static func failure(_ error: any Error) -> String? {
        switch (error as? URLError)?.code {
        case .timedOut?:
            "timed out"
        case .networkConnectionLost?:
            "lost its connection"
        default:
            nil
        }
    }
}
