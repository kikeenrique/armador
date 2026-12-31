//
//  GameCenterReadFailure.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The line a failed read of App Store Connect ends `armador game-center` with.
public enum GameCenterReadFailure {
    /// Names the HTTP `status` when there was one, what App Store Connect said, and that nothing was written.
    public static func line(status: Int?, detail: String?) -> String {
        let reason = switch status {
        case 401?:
            "App Store Connect answered 401: the API key was not accepted"
        case 403?:
            "App Store Connect answered 403: the API key's role may not read this"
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
        return "✗ game-center: " + reason + (detail.map { " (\($0))" } ?? "") + ". Nothing was written."
    }
}
