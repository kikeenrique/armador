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
    /// Links an activity to the leaderboards with those vendor identifiers, beside the ones it is linked to.
    case linkLeaderboards(GameCenterPlace, [String])

    /// The kinds of step, in the order they are carried out: each needs what the ones before it made.
    public enum Kind: CaseIterable, Sendable {
        case enableGameCenter, createEntry, updateEntry, createLocalization, updateLocalization
        case sendPicture, resumePicture, linkLeaderboards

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
            case .linkLeaderboards:
                "link leaderboards"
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
        case .linkLeaderboards:
            .linkLeaderboards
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
             let .resumePicture(place, _):
            "\(kind.label): \(place)"
        case let .linkLeaderboards(place, leaderboards):
            "\(kind.label): \(place) to \(leaderboards.joined(separator: ", "))"
        }
    }
}
