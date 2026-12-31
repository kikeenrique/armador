//
//  GameCenterFakeStore.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
@testable import ArmadorCore

/// An App Store Connect in memory: what is written to it is read back from it. It records each call that a
/// real writer would send as one request, and answers the calls a test names with an error, before anything
/// is stored.
actor GameCenterFakeStore: GameCenterRemoteReader, GameCenterRemoteWriter {
    /// What App Store Connect answers a refused write with.
    struct Refusal: Error, Equatable {
    }

    private struct Picture {
        let id: String
        let size: Int
        var received = 0
        var state = GameCenterPicture.waitingState
    }

    private struct Localization {
        let id: String
        let locale: String
        var attributes: [String: GameCenterValue]
        var picture: Picture?
    }

    private struct Entry {
        let id: String
        let place: GameCenterPlace
        var attributes: [String: GameCenterValue]
        var version: GameCenterEntryVersion?
        var localizations: [Localization] = []
        /// An activity's default picture and the ids of the leaderboards it is linked to.
        var picture: Picture?
        var links: [String] = []
    }

    /// The writer's calls, in order, one that was refused included.
    private(set) var calls: [String] = []
    private var detailID: String?
    private var stored: [Entry] = []
    private var lastID = 0
    /// The errors to answer with, by the number of the call, the first being 1.
    private let refusals: [Int: any Error]
    /// The errors that take the place of the answer to a creation that is stored, by the number of the call.
    private let lostAnswers: [Int: any Error]
    /// Whether creating an entry answers without the version's id.
    private let hidesVersion: Bool
    /// Whether an activity is created without a version, whatever its request names.
    private let leavesActivityWithoutVersion: Bool
    /// The state a picture takes once it is marked as sent.
    private let stateAfterSending: String

    init(refusals: [Int: any Error] = [:],
         lostAnswers: [Int: any Error] = [:],
         hidesVersion: Bool = false,
         leavesActivityWithoutVersion: Bool = false,
         stateAfterSending: String = GameCenterPicture.processedState) {
        self.refusals = refusals
        self.lostAnswers = lostAnswers
        self.hidesVersion = hidesVersion
        self.leavesActivityWithoutVersion = leavesActivityWithoutVersion
        self.stateAfterSending = stateAfterSending
    }

    // MARK: Reading

    func detail() -> GameCenterRemoteDetail? {
        detailID.map { GameCenterRemoteDetail(id: $0) }
    }

    func entries(of kind: GameCenterKind, detailID _: String) -> [GameCenterEntry] {
        stored.filter { $0.place.kind == kind }.map { entry in
            GameCenterEntry(id: entry.id,
                            kind: kind,
                            vendorIdentifier: entry.place.vendorIdentifier,
                            attributes: entry.attributes.merging(["archived": .flag(false)]) { first, _ in first },
                            version: entry.version,
                            links: stored.filter { entry.links.contains($0.id) }.map(\.place.vendorIdentifier))
        }
    }

    func defaultPicture(versionID: String) -> GameCenterPicture? {
        stored.first { $0.version?.id == versionID }?.picture.map {
            GameCenterPicture(id: $0.id, fileSize: $0.size, deliveryState: $0.state)
        }
    }

    func localizations(of _: GameCenterKind, versionID: String) -> [GameCenterLocalization] {
        stored.filter { $0.version?.id == versionID }.flatMap(\.localizations).map { localization in
            GameCenterLocalization(id: localization.id,
                                   locale: localization.locale,
                                   attributes: localization.attributes,
                                   picture: localization.picture.map {
                                       GameCenterPicture(id: $0.id, fileSize: $0.size, deliveryState: $0.state)
                                   })
        }
    }

    // MARK: Writing

    func enableGameCenter() throws -> String {
        try record("enable")
        detailID = "detail"
        try loseAnswer()
        return "detail"
    }

    func createEntry(_ entry: GameCenterPlace,
                     attributes: [String: GameCenterValue],
                     detailID _: String) throws -> GameCenterCreatedEntry {
        try record("create \(entry)")
        guard !stored.contains(where: { $0.place == entry }) else {
            throw Refusal()
        }
        let id = nextID()
        let version = entry.kind == .activity && leavesActivityWithoutVersion ? nil : newVersion()
        stored.append(Entry(id: id, place: entry, attributes: attributes, version: version))
        try loseAnswer()
        return GameCenterCreatedEntry(id: id, versionID: hidesVersion ? nil : version?.id)
    }

    func newestVersionID(of _: GameCenterKind, entryID: String) throws -> String? {
        try record("ask version")
        return stored.first { $0.id == entryID }?.version?.id
    }

    func createActivityVersion(activityID: String) throws -> String {
        try record("create version")
        guard let index = stored.firstIndex(where: { $0.id == activityID && $0.version == nil }) else {
            throw Refusal()
        }
        let version = newVersion()
        stored[index].version = version
        try loseAnswer()
        return version.id
    }

    func link(activityID: String, leaderboardIDs: [String]) throws {
        try record("link \(leaderboardIDs.count)")
        let known = Set(stored.filter { $0.place.kind == .leaderboard }.map(\.id))
        guard known.isSuperset(of: leaderboardIDs),
              let index = stored.firstIndex(where: { $0.id == activityID && $0.place.kind == .activity }) else {
            throw Refusal()
        }
        stored[index].links += leaderboardIDs
        try loseAnswer()
    }

    func updateEntry(of _: GameCenterKind, id: String, attributes: [String: GameCenterValue]) throws {
        try record("update entry \(attributes.keys.sorted().joined(separator: ","))")
        for index in stored.indices where stored[index].id == id {
            stored[index].attributes.merge(attributes) { $1 }
        }
    }

    func createLocalization(of _: GameCenterKind,
                            locale: String,
                            attributes: [String: GameCenterValue],
                            versionID: String) throws -> String {
        try record("create localization \(locale)")
        guard let index = stored.firstIndex(where: { $0.version?.id == versionID }),
              !stored[index].localizations.contains(where: { $0.locale == locale }) else {
            throw Refusal()
        }
        let id = nextID()
        stored[index].localizations.append(Localization(id: id, locale: locale, attributes: attributes))
        try loseAnswer()
        return id
    }

    func updateLocalization(of _: GameCenterKind, id: String, attributes: [String: GameCenterValue]) throws {
        try record("update localization \(attributes.keys.sorted().joined(separator: ","))")
        change(localization: id) { $0.attributes.merge(attributes) { $1 } }
    }

    func createPicture(of _: GameCenterKind,
                       file: GameCenterPictureFile,
                       localizationID: String) throws -> GameCenterPictureUpload {
        try record("create picture \(file.name)")
        let id = nextID()
        change(localization: localizationID) { $0.picture = Picture(id: id, size: file.size) }
        try loseAnswer()
        return try upload(id: id, size: file.size)
    }

    func createDefaultPicture(file: GameCenterPictureFile, versionID: String) throws -> GameCenterPictureUpload {
        try record("create default picture \(file.name)")
        guard let index = stored.firstIndex(where: { $0.version?.id == versionID && $0.picture == nil }) else {
            throw Refusal()
        }
        let id = nextID()
        stored[index].picture = Picture(id: id, size: file.size)
        try loseAnswer()
        return try upload(id: id, size: file.size)
    }

    func pictureUpload(of _: GameCenterKind, id: String) throws -> GameCenterPictureUpload {
        try record("ask upload")
        let pictures = stored.compactMap(\.picture) + stored.flatMap(\.localizations).compactMap(\.picture)
        let size = pictures.first { $0.id == id }?.size
        return try upload(id: id, size: size ?? 0)
    }

    func send(_ bytes: Data, as part: GameCenterPictureUpload.Part) throws {
        try record("send \(bytes.count) bytes")
        let id = part.url.lastPathComponent
        change(picture: id) { $0.received += bytes.count }
    }

    func markPictureSent(of _: GameCenterKind, id: String) throws {
        try record("mark sent")
        change(picture: id) { $0.state = $0.received == $0.size ? stateAfterSending : GameCenterPicture.failedState }
    }

    // MARK: Helpers

    private func record(_ call: String) throws {
        calls.append(call)
        if let error = refusals[calls.count] {
            throw error
        }
    }

    private func loseAnswer() throws {
        if let error = lostAnswers[calls.count] {
            throw error
        }
    }

    private func nextID() -> String {
        lastID += 1
        return "id-\(lastID)"
    }

    private func newVersion() -> GameCenterEntryVersion {
        GameCenterEntryVersion(id: nextID(), number: 1, state: "PREPARE_FOR_SUBMISSION")
    }

    /// Two parts, so that a part's place in the file counts.
    private func upload(id: String, size: Int) throws -> GameCenterPictureUpload {
        guard let url = URL(string: "https://upload.example.com/\(id)") else {
            throw Refusal()
        }
        return GameCenterPictureUpload(id: id, parts: [
            .init(method: "PUT", url: url, offset: 0, length: 60),
            .init(method: "PUT", url: url, offset: 60, length: size - 60)
        ])
    }

    private func change(localization id: String, _ body: (inout Localization) -> Void) {
        for entry in stored.indices {
            for index in stored[entry].localizations.indices where stored[entry].localizations[index].id == id {
                body(&stored[entry].localizations[index])
            }
        }
    }

    private func change(picture id: String, _ body: (inout Picture) -> Void) {
        for index in stored.indices {
            if var picture = stored[index].picture, picture.id == id {
                body(&picture)
                stored[index].picture = picture
            }
        }

        for localization in stored.flatMap(\.localizations) where localization.picture?.id == id {
            change(localization: localization.id) { localization in
                guard var picture = localization.picture else {
                    return
                }
                body(&picture)
                localization.picture = picture
            }
        }
    }
}
