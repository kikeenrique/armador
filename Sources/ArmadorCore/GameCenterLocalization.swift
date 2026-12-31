//
//  GameCenterLocalization.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The texts and the picture of a Game Center entry in one language.
public struct GameCenterLocalization: Equatable, Sendable {
    public let locale: String
    /// The attributes by name; one the resources file does not hold is absent.
    public let attributes: [String: GameCenterValue]
    public let picture: GameCenterPicture?

    public init(locale: String, attributes: [String: GameCenterValue], picture: GameCenterPicture? = nil) {
        self.locale = locale
        self.attributes = attributes
        self.picture = picture
    }
}
