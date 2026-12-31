//
//  GameCenterLocalizationComparison.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One localization of an entry, compared.
public struct GameCenterLocalizationComparison: Equatable, Sendable {
    public let locale: String
    /// How the texts stand.
    public let difference: GameCenterDifference
    /// Each attribute that differs, `name: old → new`.
    public let changes: [String]
    /// How the picture stands; nil when neither side has one.
    public let picture: GameCenterDifference?
    /// The two sizes of a picture that differs.
    public let pictureChange: String?
    /// The state of a picture App Store Connect has taken and not finished processing.
    public let pictureProblem: String?
    /// The file's localization; nil when only App Store Connect has it.
    let file: GameCenterLocalization?
    /// App Store Connect's localization; nil when only the file has it.
    let stored: GameCenterLocalization?

    /// Whether anything is to be told about it.
    public var isUnchanged: Bool {
        difference == .unchanged && [nil, .unchanged].contains(picture) && pictureProblem == nil
    }

    /// Compares one locale, which at least one side has.
    init(locale: String, bundle: GameCenterLocalization?, remote: GameCenterLocalization?) {
        self.locale = locale
        file = bundle
        stored = remote
        changes = GameCenterComparison.changes(from: remote?.attributes, to: bundle?.attributes)
        switch (bundle, remote) {
        case (_, nil):
            difference = .new
        case (nil, _):
            difference = .onlyRemote
        case (_?, _?):
            difference = changes.isEmpty ? .unchanged : .changed
        }
        var pictureChange: String?
        switch (bundle?.picture, remote?.picture) {
        case (nil, nil):
            picture = nil
        case (_?, nil):
            picture = .new
        case (nil, _?):
            picture = .onlyRemote
        case let (file?, stored?):
            // The interface gives a picture's size and no checksum, so an equal size is all that is known.
            if let old = stored.fileSize, let new = file.fileSize {
                picture = old == new ? .unchanged : .changed
                pictureChange = old == new ? nil : "\(old) → \(new) bytes"
            } else {
                picture = .notCompared
            }
        }
        self.pictureChange = pictureChange
        pictureProblem = remote?.picture?.deliveryState.flatMap { $0 == GameCenterPicture.processedState ? nil : $0 }
    }
}
