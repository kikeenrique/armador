//
//  GameCenterEntry.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// An achievement or a leaderboard, in the resources file or in App Store Connect.
public struct GameCenterEntry: Equatable, Sendable {
    public let kind: GameCenterKind
    /// The identifier the app reports progress and scores to, the same on both sides.
    public let vendorIdentifier: String
    /// The attributes by name; one the resources file does not hold is absent.
    public let attributes: [String: GameCenterValue]
    public let localizations: [GameCenterLocalization]
    /// The newest version App Store Connect holds; nil for an entry of the file.
    public let version: GameCenterEntryVersion?

    public init(kind: GameCenterKind,
                vendorIdentifier: String,
                attributes: [String: GameCenterValue],
                localizations: [GameCenterLocalization] = [],
                version: GameCenterEntryVersion? = nil) {
        self.kind = kind
        self.vendorIdentifier = vendorIdentifier
        self.attributes = attributes
        self.localizations = localizations
        self.version = version
    }

    /// The same entry with `localizations`.
    public func with(localizations: [GameCenterLocalization]) -> Self {
        Self(kind: kind,
             vendorIdentifier: vendorIdentifier,
             attributes: attributes,
             localizations: localizations,
             version: version)
    }
}
