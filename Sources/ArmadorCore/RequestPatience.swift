//
//  RequestPatience.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Repeats a request refused for its rate, once the time the answer names has passed.
public struct RequestPatience: Sendable {
    /// The seconds waited when the answer names none. Apple documents a header with the requests left in
    /// the last hour and none with a time, and requests come free as the hour rolls on.
    public static let defaultWait = 60
    /// The most seconds one request is waited for, all its waits together: Apple counts the limit by the
    /// hour, so a longer wait would not be about it.
    public static let longestWait = 3600

    private let sleep: @Sendable (Int) async throws -> Void
    private let say: @Sendable (String) -> Void

    /// - Parameters:
    ///   - sleep: Waits a number of seconds.
    ///   - say: Prints a line.
    public init(sleep: @escaping @Sendable (Int) async throws -> Void, say: @escaping @Sendable (String) -> Void) {
        self.sleep = sleep
        self.say = say
    }

    /// The answer to `request`, sent again after each ``RequestLimitError`` while the longest wait allows;
    /// any other error is thrown at once.
    public func run<Answer: Sendable>(_ request: @Sendable () async throws -> Answer) async throws -> Answer {
        var left = Self.longestWait
        while true {
            do {
                return try await request()
            } catch let limit as RequestLimitError where left > 0 {
                // An answer that says zero would have the same request sent in a tight loop.
                let seconds = min(max(limit.retryAfter ?? Self.defaultWait, 1), left)
                let source = limit.retryAfter == nil ? "the answer names no time" : "as the answer says"
                say("… App Store Connect answered 429, the API key's request limit: waiting \(seconds) s (\(source)), "
                    + "then the same request again")
                try await sleep(seconds)
                left -= seconds
            }
        }
    }
}
