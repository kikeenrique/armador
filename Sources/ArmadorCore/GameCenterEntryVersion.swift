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
    /// The states in which armador writes to a version. Apple's pages list the states without saying which
    /// can be edited, so only the one whose name says that nothing was submitted yet is here.
    public static let editableStates: Set<String> = ["PREPARE_FOR_SUBMISSION"]

    /// App Store Connect's id of the version.
    public let id: String
    public let number: Int
    /// Its review state (`LIVE`, `PREPARE_FOR_SUBMISSION`); nil when none is given.
    public let state: String?

    /// Whether armador writes to it.
    public var isEditable: Bool {
        state.map(Self.editableStates.contains) ?? false
    }

    public init(id: String, number: Int, state: String?) {
        self.id = id
        self.number = number
        self.state = state
    }
}
