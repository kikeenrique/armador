//
//  GameCenterDifference.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How an entry, a localization or a picture of the resources file stands against App Store Connect.
public enum GameCenterDifference: CaseIterable, Sendable {
    /// Only the file has it.
    case new
    /// Both have it and they differ.
    case changed
    /// Both have it and nothing that was compared differs.
    case unchanged
    /// Only App Store Connect has it; it is reported and never touched.
    case onlyRemote
    /// Both have it and its content could not be compared.
    case notCompared

    /// The state in words.
    public var label: String {
        switch self {
        case .new:
            "new"
        case .changed:
            "changed"
        case .unchanged:
            "unchanged"
        case .onlyRemote:
            "only in App Store Connect"
        case .notCompared:
            "present, content not compared"
        }
    }

    /// The sign a detail line opens with.
    var sign: String {
        switch self {
        case .new:
            "+"
        case .changed:
            "~"
        case .unchanged:
            "="
        case .onlyRemote,
             .notCompared:
            "?"
        }
    }
}
