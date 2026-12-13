//
//  MicrophoneGrantState.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What the user's privacy database says about the simulator trampoline's microphone access.
public enum MicrophoneGrantState: Equatable, Sendable {
    /// No row for the client: macOS has never been asked, so the first simulator boot raises the prompt.
    case absent
    /// `auth_value` 2: access is allowed, nothing to do.
    case allowed
    /// A row exists with another `auth_value` (0 denied, 1 unknown, 3 limited).
    case notAllowed(authValue: Int)

    /// The `auth_value` that means "allowed" in `TCC.db`.
    public static let allowedAuthValue = 2

    /// A short, plain description for the log.
    public var summary: String {
        switch self {
        case .absent:
            "no row (macOS has not been asked yet)"
        case .allowed:
            "allowed (auth_value \(Self.allowedAuthValue))"
        case let .notAllowed(authValue):
            "not allowed (auth_value \(authValue))"
        }
    }
}
