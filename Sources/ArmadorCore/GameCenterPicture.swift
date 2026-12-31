//
//  GameCenterPicture.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// The picture of one localization, in the resources file or in App Store Connect.
public struct GameCenterPicture: Equatable, Sendable {
    /// The state App Store Connect gives a picture it has taken and processed.
    public static let processedState = "COMPLETE"

    /// The file's size in bytes; nil when App Store Connect gives none.
    public let fileSize: Int?
    /// App Store Connect's delivery state; nil for a file of the bundle, or when it gives none.
    public let deliveryState: String?

    public init(fileSize: Int?, deliveryState: String? = nil) {
        self.fileSize = fileSize
        self.deliveryState = deliveryState
    }
}
