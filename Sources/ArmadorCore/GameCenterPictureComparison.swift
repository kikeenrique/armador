//
//  GameCenterPictureComparison.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One picture, compared.
public struct GameCenterPictureComparison: Equatable, Sendable {
    /// How the picture stands; nil when neither side has one.
    public let difference: GameCenterDifference?
    /// The two sizes of a picture that differs.
    public let change: String?
    /// The state of a picture App Store Connect has taken and not finished processing.
    public let problem: String?
    /// The file's picture; nil when only App Store Connect has one.
    let file: GameCenterPicture?
    /// App Store Connect's picture; nil when only the file has one.
    let stored: GameCenterPicture?

    /// Whether anything is to be told about it.
    public var isUnchanged: Bool {
        [nil, .unchanged].contains(difference) && problem == nil
    }

    init(file: GameCenterPicture?, stored: GameCenterPicture?) {
        self.file = file
        self.stored = stored
        var change: String?
        switch (file, stored) {
        case (nil, nil):
            difference = nil
        case (_?, nil):
            difference = .new
        case (nil, _?):
            difference = .onlyRemote
        case let (file?, stored?):
            // The interface gives a picture's size and no checksum, so an equal size is all that is known.
            if let old = stored.fileSize, let new = file.fileSize {
                difference = old == new ? .unchanged : .changed
                change = old == new ? nil : "\(old) → \(new) bytes"
            } else {
                difference = .notCompared
            }
        }
        self.change = change
        problem = stored?.deliveryState.flatMap { $0 == GameCenterPicture.processedState ? nil : $0 }
    }

    /// Whether App Store Connect is still processing the file's picture. One that still reads as waiting counts
    /// on a version armador writes to: a list may lag behind the write.
    func isInProcessing(under version: GameCenterEntryVersion?) -> Bool {
        problem == GameCenterPicture.processingState
            || (problem == GameCenterPicture.waitingState && version?.isEditable == true)
    }
}
