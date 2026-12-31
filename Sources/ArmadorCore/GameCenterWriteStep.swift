//
//  GameCenterWriteStep.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// One thing `armador game-center --apply` writes. There is no step that deletes, archives, submits or
/// releases.
public enum GameCenterWriteStep: Equatable, Sendable, CustomStringConvertible {
    /// Gives the app its Game Center record.
    case enableGameCenter
    /// Creates an entry together with its first version.
    case createEntry(GameCenterPlace, [String: GameCenterValue])
    /// Changes the attributes given and no other.
    case updateEntry(GameCenterPlace, [String: GameCenterValue])
    case createLocalization(GameCenterPlace, [String: GameCenterValue])
    /// Changes the attributes given and no other.
    case updateLocalization(GameCenterPlace, [String: GameCenterValue])
    /// Creates a picture, sends its bytes and marks it as sent.
    case sendPicture(GameCenterPlace, GameCenterPictureFile)
    /// Sends the bytes of a picture that was created and still waits for them.
    case resumePicture(GameCenterPlace, GameCenterPictureFile)
    /// Creates a picture for a language that has one of another size.
    case replacePicture(GameCenterPlace, GameCenterPictureFile)

    /// The kinds of step, in the order they are carried out: each needs what the ones before it made.
    ///
    /// Replacing comes last. Apple's page on uploading says that a picture already sent is deleted before
    /// another is made, and armador deletes nothing, so a refusal is likelier there than anywhere else and
    /// must not keep the rest from being written.
    public enum Kind: CaseIterable, Sendable {
        case enableGameCenter, createEntry, updateEntry, createLocalization, updateLocalization
        case sendPicture, resumePicture, replacePicture

        /// What the plan and the end report call it.
        public var label: String {
            switch self {
            case .enableGameCenter:
                "enable Game Center"
            case .createEntry:
                "create entry"
            case .updateEntry:
                "change entry"
            case .createLocalization:
                "create localization"
            case .updateLocalization:
                "change localization"
            case .sendPicture:
                "send picture"
            case .resumePicture:
                "send the bytes of a waiting picture"
            case .replacePicture:
                "replace picture"
            }
        }
    }

    public var kind: Kind {
        switch self {
        case .enableGameCenter:
            .enableGameCenter
        case .createEntry:
            .createEntry
        case .updateEntry:
            .updateEntry
        case .createLocalization:
            .createLocalization
        case .updateLocalization:
            .updateLocalization
        case .sendPicture:
            .sendPicture
        case .resumePicture:
            .resumePicture
        case .replacePicture:
            .replacePicture
        }
    }

    public var description: String {
        switch self {
        case .enableGameCenter:
            kind.label
        case let .createEntry(place, _),
             let .updateEntry(place, _),
             let .createLocalization(place, _),
             let .updateLocalization(place, _),
             let .sendPicture(place, _),
             let .resumePicture(place, _),
             let .replacePicture(place, _):
            "\(kind.label): \(place)"
        }
    }
}
