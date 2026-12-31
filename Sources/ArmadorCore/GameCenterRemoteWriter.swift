//
//  GameCenterRemoteWriter.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Writes an app's Game Center resources to App Store Connect. It has no call that deletes, archives, submits
/// or releases.
///
/// Each method is one request, so that one refused for its rate is repeated alone.
public protocol GameCenterRemoteWriter: Sendable {
    /// Gives the app a Game Center record and returns the record's id.
    func enableGameCenter() async throws -> String

    /// Creates an entry together with its first version.
    func createEntry(_ entry: GameCenterPlace,
                     attributes: [String: GameCenterValue],
                     detailID: String) async throws -> GameCenterCreatedEntry

    /// The id of an entry's newest version, asked when creating the entry did not give it.
    func newestVersionID(of kind: GameCenterKind, entryID: String) async throws -> String?

    /// Creates a version of an activity that has none and returns its id.
    func createActivityVersion(activityID: String) async throws -> String

    /// Links an activity to leaderboards, beside those it is linked to.
    func link(activityID: String, leaderboardIDs: [String]) async throws

    /// Sets the attributes given of an entry.
    func updateEntry(of kind: GameCenterKind, id: String, attributes: [String: GameCenterValue]) async throws

    /// Creates a localization under a version and returns its id.
    func createLocalization(of kind: GameCenterKind,
                            locale: String,
                            attributes: [String: GameCenterValue],
                            versionID: String) async throws -> String

    /// Sets the attributes given of a localization.
    func updateLocalization(of kind: GameCenterKind, id: String, attributes: [String: GameCenterValue]) async throws

    /// Creates the picture of a localization, without its bytes.
    func createPicture(of kind: GameCenterKind,
                       file: GameCenterPictureFile,
                       localizationID: String) async throws -> GameCenterPictureUpload

    /// Creates the default picture of a version of an activity, without its bytes.
    func createDefaultPicture(file: GameCenterPictureFile, versionID: String) async throws -> GameCenterPictureUpload

    /// How the bytes of a picture that still waits for them are to be sent.
    func pictureUpload(of kind: GameCenterKind, id: String) async throws -> GameCenterPictureUpload

    /// Sends one part of a picture's bytes.
    func send(_ bytes: Data, as part: GameCenterPictureUpload.Part) async throws

    /// Says that all the bytes of a picture were sent.
    func markPictureSent(of kind: GameCenterKind, id: String) async throws
}
