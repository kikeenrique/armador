//
//  GameCenterPictureFile.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// A picture file of the bundle that is to be sent.
public struct GameCenterPictureFile: Equatable, Sendable {
    /// Its path inside the bundle.
    public let path: String
    /// Its size in bytes when the bundle was checked.
    public let size: Int

    /// Its name without the folders.
    public var name: String {
        path.split(separator: "/").last.map(String.init) ?? path
    }

    public init(path: String, size: Int) {
        self.path = path
        self.size = size
    }
}
