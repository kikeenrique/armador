//
//  GameCenterReadFailure.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What `armador game-center` says of a failed request to App Store Connect.
public enum GameCenterReadFailure {
    /// The line a failed read ends the command with: the reason, and that nothing was written.
    public static func line(status: Int?, detail: String?) -> String {
        "✗ game-center: " + reason(status: status, detail: detail) + ". Nothing was written."
    }

    /// Names the HTTP `status` when there was one and what App Store Connect said.
    ///
    /// - Parameters:
    ///   - status: The answer's HTTP status; nil when there was no answer.
    ///   - detail: What App Store Connect said, or what is wrong with its answer.
    ///   - isWrite: Whether the request may have been a write.
    public static func reason(status: Int?, detail: String?, isWrite: Bool = false) -> String {
        let reason = switch status {
        case 401?:
            "App Store Connect answered 401: the API key was not accepted"
        case 403?:
            "App Store Connect answered 403: the API key's role may not \(isWrite ? "write" : "read") this"
        case 429?:
            "App Store Connect answered 429: the API key's request limit is reached, run it again later"
        case let status? where status >= 500:
            "App Store Connect answered \(status): a failure on its side, run it again later"
        case let status? where status >= 400:
            "App Store Connect answered \(status)"
        case .some,
             nil:
            "the answer of App Store Connect could not be read"
        }
        return reason + (detail.map { " (\($0))" } ?? "")
    }
}
