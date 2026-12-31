//
//  GameCenterTransport.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import BagbutikCore
import Foundation

// On Linux `URLRequest`'s and `URLResponse`'s module is FoundationNetworking.
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Sends the requests of `armador game-center --apply`, each through the log that refuses what the command is
/// not made of. An answer 429 becomes a `RequestLimitError` here, where its header can still be read.
struct GameCenterTransport: Sendable {
    let log: WritingRequestLog
    let fetch: FetchData

    /// Sends a request to App Store Connect.
    func api(_ request: URLRequest, delegate: (any URLSessionTaskDelegate)?) async throws -> (Data, URLResponse) {
        try await log.admit(method: request.httpMethod, path: request.url?.path)
        return try await answer(to: request, delegate: delegate)
    }

    /// Sends some of a picture's bytes to a host App Store Connect named.
    func upload(_ request: URLRequest) async throws -> (Data, URLResponse) {
        try await log.admitUpload(method: request.httpMethod, scheme: request.url?.scheme)
        return try await answer(to: request, delegate: nil)
    }

    private func answer(to request: URLRequest,
                        delegate: (any URLSessionTaskDelegate)?) async throws -> (Data, URLResponse) {
        let answer = try await fetch(request, delegate)
        let response = answer.1 as? HTTPURLResponse
        await log.answered(status: response?.statusCode)
        guard response?.statusCode != 429 else {
            throw RequestLimitError(retryAfterHeader: response?.value(forHTTPHeaderField: "Retry-After"))
        }
        return answer
    }
}
