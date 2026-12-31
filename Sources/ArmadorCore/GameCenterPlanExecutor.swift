//
//  GameCenterPlanExecutor.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Carries out a ``GameCenterPlan`` step by step, one request at a time, and stops at the first failure that
/// is not the request limit.
public struct GameCenterPlanExecutor<Writer: GameCenterRemoteWriter>: Sendable {
    private let writer: Writer
    private let patience: RequestPatience
    private let pictureData: @Sendable (String) throws -> Data
    private let say: @Sendable (String) -> Void

    /// - Parameters:
    ///   - writer: Sends the requests.
    ///   - patience: Waits out the request limit.
    ///   - pictureData: The bytes of the picture at a path inside the bundle.
    ///   - say: Prints a line of progress.
    public init(writer: Writer,
                patience: RequestPatience,
                pictureData: @escaping @Sendable (String) throws -> Data,
                say: @escaping @Sendable (String) -> Void) {
        self.writer = writer
        self.patience = patience
        self.pictureData = pictureData
        self.say = say
    }

    /// Carries out the steps in order and tells how far it came.
    public func run(_ plan: GameCenterPlan) async -> GameCenterWriteOutcome {
        var ids = plan.ids
        for (index, step) in plan.steps.enumerated() {
            say("[\(index + 1)/\(plan.steps.count)] \(step)")
            do {
                try await carryOut(step, ids: &ids)
            } catch {
                return GameCenterWriteOutcome(done: Array(plan.steps.prefix(index)), stop: .init(step: step, error: error))
            }
        }
        return GameCenterWriteOutcome(done: plan.steps, stop: nil)
    }

    private func carryOut(_ step: GameCenterWriteStep, ids: inout GameCenterKnownIDs) async throws {
        switch step {
        case .enableGameCenter:
            ids.detail = try await patience.run { try await writer.enableGameCenter() }
        case let .createEntry(place, attributes):
            try await createEntry(place, attributes: attributes, ids: &ids)
        case let .updateEntry(place, attributes):
            let id = try GameCenterKnownIDs.id(ids.entries, place)
            try await patience.run { try await writer.updateEntry(of: place.kind, id: id, attributes: attributes) }
        case let .createLocalization(place, attributes):
            let versionID = try GameCenterKnownIDs.id(ids.versions, place.entry)
            ids.localizations[place] = try await patience.run {
                try await writer.createLocalization(of: place.kind,
                                                    locale: place.locale ?? "",
                                                    attributes: attributes,
                                                    versionID: versionID)
            }
        case let .updateLocalization(place, attributes):
            let id = try GameCenterKnownIDs.id(ids.localizations, place)
            try await patience.run { try await writer.updateLocalization(of: place.kind, id: id, attributes: attributes) }
        case let .sendPicture(place, file),
             let .replacePicture(place, file):
            // Read first: a file that is gone or has changed must not leave an empty picture behind.
            let data = try data(of: file)
            let localizationID = try GameCenterKnownIDs.id(ids.localizations, place)
            let upload = try await patience.run {
                try await writer.createPicture(of: place.kind, file: file, localizationID: localizationID)
            }
            try await send(data, upload: upload, kind: place.kind)
        case let .resumePicture(place, file):
            let data = try data(of: file)
            let id = try GameCenterKnownIDs.id(ids.pictures, place)
            let upload = try await patience.run { try await writer.pictureUpload(of: place.kind, id: id) }
            try await send(data, upload: upload, kind: place.kind)
        }
    }

    private func createEntry(_ place: GameCenterPlace,
                             attributes: [String: GameCenterValue],
                             ids: inout GameCenterKnownIDs) async throws {
        guard let detailID = ids.detail else {
            throw GameCenterWriteError.missingID("the app's Game Center record")
        }
        let created = try await patience.run {
            try await writer.createEntry(place, attributes: attributes, detailID: detailID)
        }
        ids.entries[place] = created.id
        if let versionID = created.versionID {
            ids.versions[place] = versionID
        } else {
            ids.versions[place] = try await patience.run {
                try await writer.newestVersionID(of: place.kind, entryID: created.id)
            }
        }
    }

    private func data(of file: GameCenterPictureFile) throws -> Data {
        let data = try pictureData(file.path)
        guard data.count == file.size else {
            throw GameCenterWriteError.pictureChanged(path: file.path, planned: file.size, found: data.count)
        }
        return data
    }

    private func send(_ data: Data, upload: GameCenterPictureUpload, kind: GameCenterKind) async throws {
        let parts = upload.parts.compactMap { part in part.bytes(of: data).map { (part, $0) } }
        guard !parts.isEmpty, parts.count == upload.parts.count else {
            throw GameCenterWriteError.noUploadInstructions
        }
        for (part, bytes) in parts {
            try await patience.run { try await writer.send(bytes, as: part) }
        }
        try await patience.run { try await writer.markPictureSent(of: kind, id: upload.id) }
    }
}
