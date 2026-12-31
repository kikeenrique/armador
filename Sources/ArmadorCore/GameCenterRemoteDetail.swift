//
//  GameCenterRemoteDetail.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// App Store Connect's Game Center record of an app. An app without one has Game Center off.
public struct GameCenterRemoteDetail: Equatable, Sendable {
    /// App Store Connect's id of the record.
    public let id: String
    /// Whether the app shares entries with others through a Game Center group.
    public let isInGroup: Bool
    /// The vendor identifiers the first version of Apple's interface lists, as many as it includes with the
    /// record.
    public let firstInterfaceIdentifiers: [GameCenterKind: Set<String>]

    public init(id: String, isInGroup: Bool = false, firstInterfaceIdentifiers: [GameCenterKind: Set<String>] = [:]) {
        self.id = id
        self.isInGroup = isInGroup
        self.firstInterfaceIdentifiers = firstInterfaceIdentifiers
    }
}
