//
//  GameCenterCreatedEntry.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The ids App Store Connect gives a new entry.
public struct GameCenterCreatedEntry: Equatable, Sendable {
    public let id: String
    /// The id of the version created with it; nil when the answer does not hold it.
    public let versionID: String?

    public init(id: String, versionID: String?) {
        self.id = id
        self.versionID = versionID
    }
}
