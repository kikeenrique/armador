//
//  GameCenterEntry.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// An achievement, a leaderboard or an activity, in the resources file or in App Store Connect.
public struct GameCenterEntry: Equatable, Sendable {
    /// App Store Connect's id of the entry; nil for an entry of the file.
    public let id: String?
    public let kind: GameCenterKind
    /// The identifier the app reports progress and scores to, the same on both sides.
    public let vendorIdentifier: String
    /// The attributes by name; one the resources file does not hold is absent.
    public let attributes: [String: GameCenterValue]
    public private(set) var localizations: [GameCenterLocalization]
    /// The newest version App Store Connect holds; nil for an entry of the file.
    public let version: GameCenterEntryVersion?
    /// The default picture of an activity; nil for the other kinds, whose pictures are their localizations'.
    public private(set) var picture: GameCenterPicture?
    /// The vendor identifiers of the leaderboards an activity is linked to; empty for the other kinds.
    public private(set) var links: [String]
    /// Whether App Store Connect holds more links of the activity than it gave.
    public let hasUnreadLinks: Bool

    /// The attributes a new entry is written with: those that hold something, less the one armador never
    /// writes.
    var writtenAttributes: [String: GameCenterValue] {
        attributes.filter { $0.key != "archived" && !$0.value.isEmpty }
    }

    public init(id: String? = nil,
                kind: GameCenterKind,
                vendorIdentifier: String,
                attributes: [String: GameCenterValue],
                localizations: [GameCenterLocalization] = [],
                version: GameCenterEntryVersion? = nil,
                picture: GameCenterPicture? = nil,
                links: [String] = [],
                hasUnreadLinks: Bool = false) {
        self.id = id
        self.kind = kind
        self.vendorIdentifier = vendorIdentifier
        self.attributes = attributes
        self.localizations = localizations
        self.version = version
        self.picture = picture
        self.links = links
        self.hasUnreadLinks = hasUnreadLinks
    }

    /// The same entry with `localizations`.
    public func with(localizations: [GameCenterLocalization]) -> Self {
        var copy = self
        copy.localizations = localizations
        return copy
    }

    /// The same entry with the default picture `picture`.
    public func with(picture: GameCenterPicture?) -> Self {
        var copy = self
        copy.picture = picture
        return copy
    }

    /// The same entry linked to the leaderboards `links`.
    func with(links: [String]) -> Self {
        var copy = self
        copy.links = links
        return copy
    }
}
