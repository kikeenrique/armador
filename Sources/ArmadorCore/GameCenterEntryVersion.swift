//
//  GameCenterEntryVersion.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The version of an entry App Store Connect holds: its localizations and pictures belong to it, not to the
/// entry.
public struct GameCenterEntryVersion: Equatable, Sendable {
    /// App Store Connect's id of the version.
    public let id: String
    public let number: Int
    /// Its review state (`LIVE`, `PREPARE_FOR_SUBMISSION`); nil when none is given.
    public let state: String?

    public init(id: String, number: Int, state: String?) {
        self.id = id
        self.number = number
        self.state = state
    }
}
