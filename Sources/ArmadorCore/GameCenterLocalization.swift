//
//  GameCenterLocalization.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The texts and the picture of a Game Center entry in one language.
public struct GameCenterLocalization: Equatable, Sendable {
    /// App Store Connect's id of the localization; nil for one of the file.
    public let id: String?
    public let locale: String
    /// The attributes by name; one the resources file does not hold is absent.
    public let attributes: [String: GameCenterValue]
    public let picture: GameCenterPicture?

    /// The attributes a new localization is written with: those that hold something.
    var writtenAttributes: [String: GameCenterValue] {
        attributes.filter { !$0.value.isEmpty }
    }

    public init(id: String? = nil,
                locale: String,
                attributes: [String: GameCenterValue],
                picture: GameCenterPicture? = nil) {
        self.id = id
        self.locale = locale
        self.attributes = attributes
        self.picture = picture
    }
}
