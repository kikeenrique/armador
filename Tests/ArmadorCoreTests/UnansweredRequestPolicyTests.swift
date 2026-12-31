//
//  UnansweredRequestPolicyTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import Testing
@testable import ArmadorCore
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

@Suite("Whether a request without an answer is sent again")
struct UnansweredRequestPolicyTests {
    private typealias Policy = UnansweredRequestPolicy

    @Test("a read, a change and a picture's bytes are sent again three times, each after a longer pause",
          arguments: [NamedRequest.Method.get, .patch, .put], [URLError.Code.timedOut, .networkConnectionLost])
    func sentAgain(method: NamedRequest.Method, code: URLError.Code) {
        // Given/When: the decision after no repeat, and after each one more.
        let decisions = (0 ... 3).map { Policy.decision(for: method, after: URLError(code), repeats: $0) }

        // Then: three pauses, then a stop.
        #expect(decisions == [.sendAgain(after: 5), .sendAgain(after: 15), .sendAgain(after: 30), .stop])
    }

    @Test("a creation is never sent again and is told as one that may have happened",
          arguments: [URLError.Code.timedOut, .networkConnectionLost])
    func creation(code: URLError.Code) {
        // Given/When/Then: the first failure already stops.
        #expect(Policy.decision(for: .post, after: URLError(code), repeats: 0) == .stopUnconfirmed)
    }

    @Test("any other failure stops at once, whatever the request",
          arguments: NamedRequest.Method.allCases, [
              URLError.Code.notConnectedToInternet, .cannotFindHost, .cannotConnectToHost, .secureConnectionFailed, .cancelled
          ])
    func otherFailures(method: NamedRequest.Method, code: URLError.Code) {
        // Given/When/Then: no repeat, and no word of a creation that may have happened.
        #expect(Policy.decision(for: method, after: URLError(code), repeats: 0) == .stop)
    }

    @Test("an answer that refuses is no missing answer", arguments: NamedRequest.Method.allCases)
    func refusal(method: NamedRequest.Method) {
        // Given/When/Then: armador's own errors stop.
        #expect(Policy.decision(for: method, after: GameCenterWriteError.uploadRefused(status: 403), repeats: 0) == .stop)
    }
}
