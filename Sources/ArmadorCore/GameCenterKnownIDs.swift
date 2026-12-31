//
//  GameCenterKnownIDs.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// App Store Connect's ids of what the steps of a plan write to: those the comparison read, then those the
/// steps create.
public struct GameCenterKnownIDs: Equatable, Sendable {
    /// The id of the app's Game Center record.
    var detail: String?
    var entries: [GameCenterPlace: String] = [:]
    /// The id of each entry's newest version.
    var versions: [GameCenterPlace: String] = [:]
    var localizations: [GameCenterPlace: String] = [:]
    var pictures: [GameCenterPlace: String] = [:]

    init(detail: String? = nil) {
        self.detail = detail
    }

    /// The id under `place`; throws ``GameCenterWriteError/missingID(_:)`` when there is none.
    static func id(_ ids: [GameCenterPlace: String], _ place: GameCenterPlace) throws -> String {
        guard let id = ids[place] else {
            throw GameCenterWriteError.missingID("\(place)")
        }
        return id
    }
}
