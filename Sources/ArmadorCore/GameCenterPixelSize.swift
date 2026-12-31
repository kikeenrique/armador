//
//  GameCenterPixelSize.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How many pixels a picture has.
public struct GameCenterPixelSize: Equatable, Sendable, CustomStringConvertible {
    public let width: Int
    public let height: Int

    public var description: String {
        "\(width) × \(height)"
    }

    public init(width: Int, height: Int) {
        self.width = width
        self.height = height
    }
}
