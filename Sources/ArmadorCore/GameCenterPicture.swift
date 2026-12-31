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
    /// The state of a picture that was created and whose bytes were never marked as sent.
    public static let waitingState = "AWAITING_UPLOAD"
    /// The state of a picture whose bytes App Store Connect has and is processing.
    public static let processingState = "UPLOAD_COMPLETE"
    /// The state of a picture App Store Connect could not process. It is final.
    public static let failedState = "FAILED"

    /// App Store Connect's id of the picture; nil for a file of the bundle.
    public let id: String?
    /// The file's path inside the bundle; nil for App Store Connect's picture.
    public let path: String?
    /// The file's size in bytes; nil when App Store Connect gives none.
    public let fileSize: Int?
    /// App Store Connect's delivery state; nil for a file of the bundle, or when it gives none.
    public let deliveryState: String?
    /// The file's size in pixels; nil for App Store Connect's picture.
    public let pixelSize: GameCenterPixelSize?

    public init(id: String? = nil,
                path: String? = nil,
                fileSize: Int?,
                deliveryState: String? = nil,
                pixelSize: GameCenterPixelSize? = nil) {
        self.id = id
        self.path = path
        self.fileSize = fileSize
        self.deliveryState = deliveryState
        self.pixelSize = pixelSize
    }
}
