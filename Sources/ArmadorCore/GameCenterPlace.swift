//
//  GameCenterPlace.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// What a write is about: an entry, or one of its languages.
public struct GameCenterPlace: Hashable, Sendable, CustomStringConvertible {
    public let kind: GameCenterKind
    public let vendorIdentifier: String
    /// The language; nil for the entry itself.
    public let locale: String?

    /// The entry the language belongs to.
    public var entry: Self {
        Self(kind: kind, vendorIdentifier: vendorIdentifier)
    }

    public var description: String {
        "\(kind.rawValue) \(vendorIdentifier)" + (locale.map { ", \($0)" } ?? "")
    }

    public init(kind: GameCenterKind, vendorIdentifier: String, locale: String? = nil) {
        self.kind = kind
        self.vendorIdentifier = vendorIdentifier
        self.locale = locale
    }
}
