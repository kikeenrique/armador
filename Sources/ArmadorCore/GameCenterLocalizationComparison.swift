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
    /// The file's localization; nil when only App Store Connect has it.
    let file: GameCenterLocalization?
    /// App Store Connect's localization; nil when only the file has it.
    let stored: GameCenterLocalization?
    /// The two sides' pictures, compared.
    let pictures: GameCenterPictureComparison

    /// How the picture stands; nil when neither side has one.
    public var picture: GameCenterDifference? {
        pictures.difference
    }

    /// The two sizes of a picture that differs.
    public var pictureChange: String? {
        pictures.change
    }

    /// The state of a picture App Store Connect has taken and not finished processing.
    public var pictureProblem: String? {
        pictures.problem
    }

    /// Whether anything is to be told about it.
    public var isUnchanged: Bool {
        difference == .unchanged && pictures.isUnchanged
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
        pictures = GameCenterPictureComparison(file: bundle?.picture, stored: remote?.picture)
    }
}
