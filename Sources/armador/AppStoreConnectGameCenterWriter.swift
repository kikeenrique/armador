//
//  AppStoreConnectGameCenterWriter.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import BagbutikCore
import BagbutikGameCenter
import BagbutikGameCenterModels
import BagbutikModelsShared
import Foundation

// On Linux `URLRequest`'s and `URLResponse`'s module is FoundationNetworking.
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// Writes an app's Game Center resources through Bagbutik, in the second version of Apple's interface, where
/// localizations and pictures belong to a version of an entry; activities have the first version alone.
struct AppStoreConnectGameCenterWriter: GameCenterRemoteWriter {
    /// What a request calls the version it creates with an entry: the entry's relationship and the version
    /// beside it name each other by it. Apple's example for a matchmaking rule set test writes such a local
    /// id as `${name}`.
    private static let inlineVersionID = "${version}"
    /// The most versions App Store Connect puts on a page.
    private static let pageLimit = 200

    let service: BagbutikService
    let appID: String
    /// Sends some of a picture's bytes; the address App Store Connect gives needs no token.
    let upload: @Sendable (URLRequest) async throws -> (Data, URLResponse)

    /// What of `plan` could not be put in a request, one line each, found before anything is sent.
    static func problems(in plan: GameCenterPlan) -> [String] {
        plan.steps.compactMap { step in
            do {
                try check(step)
                return nil
            } catch {
                return "\(step): \(error)"
            }
        }
    }

    func enableGameCenter() async throws -> String {
        try await service.request(.createGameCenterDetailV1(
            requestBody: .init(data: .init(relationships: .init(app: .init(data: .init(id: appID)))))
        ))
        .data
        .id
    }

    func createEntry(_ entry: GameCenterPlace,
                     attributes: [String: GameCenterValue],
                     detailID: String) async throws -> GameCenterCreatedEntry {
        switch entry.kind {
        case .achievement:
            let response = try await service.request(.createGameCenterAchievementsV2(requestBody: .init(
                data: .init(attributes: Self.newAchievement(entry.vendorIdentifier, attributes),
                            relationships: .init(gameCenterDetail: .init(data: .init(id: detailID)),
                                                 versions: .init(data: [.init(id: Self.inlineVersionID)]))),
                included: [.init(id: Self.inlineVersionID)]
            )))
            return GameCenterCreatedEntry(id: response.data.id,
                                          versionID: response.data.relationships?.versions?.data?.first?.id)
        case .leaderboard:
            let response = try await service.request(.createGameCenterLeaderboardsV2(requestBody: .init(
                data: .init(attributes: Self.newLeaderboard(entry.vendorIdentifier, attributes),
                            relationships: .init(gameCenterDetail: .init(data: .init(id: detailID)),
                                                 versions: .init(data: [.init(id: Self.inlineVersionID)]))),
                included: [.init(id: Self.inlineVersionID)]
            )))
            return GameCenterCreatedEntry(id: response.data.id,
                                          versionID: response.data.relationships?.versions?.data?.first?.id)
        case .activity:
            let response = try await service.request(.createGameCenterActivityV1(requestBody: .init(
                data: .init(attributes: Self.newActivity(entry.vendorIdentifier, attributes),
                            relationships: .init(gameCenterDetail: .init(data: .init(id: detailID)),
                                                 versions: .init(data: [.init(id: Self.inlineVersionID)]))),
                included: [.init(id: Self.inlineVersionID)]
            )))
            return GameCenterCreatedEntry(id: response.data.id,
                                          versionID: response.data.relationships?.versions?.data?.first?.id)
        }
    }

    func createActivityVersion(activityID: String) async throws -> String {
        try await service.request(.createGameCenterActivityVersionV1(requestBody: .init(
            data: .init(relationships: .init(activity: .init(data: .init(id: activityID))))
        )))
        .data
        .id
    }

    func link(activityID: String, leaderboardIDs: [String]) async throws {
        _ = try await service.request(.createLeaderboardsV2ForGameCenterActivityV1(
            id: activityID,
            requestBody: .init(data: leaderboardIDs.map { .init(id: $0) })
        ))
    }

    func newestVersionID(of kind: GameCenterKind, entryID: String) async throws -> String? {
        switch kind {
        case .achievement:
            try await service.request(.listVersionsForGameCenterAchievementsV2(
                id: entryID,
                fields: [.gameCenterAchievementVersions([.version])],
                limits: [.limit(Self.pageLimit)]
            ))
            .data
            .max { ($0.attributes?.version ?? 0) < ($1.attributes?.version ?? 0) }?
            .id
        case .leaderboard:
            try await service.request(.listVersionsForGameCenterLeaderboardsV2(
                id: entryID,
                fields: [.gameCenterLeaderboardVersions([.version])],
                limits: [.limit(Self.pageLimit)]
            ))
            .data
            .max { ($0.attributes?.version ?? 0) < ($1.attributes?.version ?? 0) }?
            .id
        case .activity:
            try await service.request(.listVersionsForGameCenterActivityV1(
                id: entryID,
                fields: [.gameCenterActivityVersions([.version])],
                limits: [.limit(Self.pageLimit)]
            ))
            .data
            .max { ($0.attributes?.version ?? 0) < ($1.attributes?.version ?? 0) }?
            .id
        }
    }

    func updateEntry(of kind: GameCenterKind, id: String, attributes: [String: GameCenterValue]) async throws {
        switch kind {
        case .achievement:
            _ = try await service.request(.updateGameCenterAchievementsV2(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: Self.changedAchievement(attributes)))
            ))
        case .leaderboard:
            _ = try await service.request(.updateGameCenterLeaderboardsV2(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: Self.changedLeaderboard(attributes)))
            ))
        case .activity:
            _ = try await service.request(.updateGameCenterActivityV1(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: Self.changedActivity(attributes)))
            ))
        }
    }

    func createLocalization(of kind: GameCenterKind,
                            locale: String,
                            attributes: [String: GameCenterValue],
                            versionID: String) async throws -> String {
        switch kind {
        case .achievement:
            try await service.request(.createGameCenterAchievementLocalizationsV2(requestBody: .init(data: .init(
                attributes: Self.newAchievementLocalization(locale, attributes),
                relationships: .init(version: .init(data: .init(id: versionID)))
            ))))
            .data
            .id
        case .leaderboard:
            try await service.request(.createGameCenterLeaderboardLocalizationsV2(requestBody: .init(data: .init(
                attributes: Self.newLeaderboardLocalization(locale, attributes),
                relationships: .init(version: .init(data: .init(id: versionID)))
            ))))
            .data
            .id
        case .activity:
            try await service.request(.createGameCenterActivityLocalizationV1(requestBody: .init(data: .init(
                attributes: Self.newActivityLocalization(locale, attributes),
                relationships: .init(version: .init(data: .init(id: versionID)))
            ))))
            .data
            .id
        }
    }

    func updateLocalization(of kind: GameCenterKind, id: String, attributes: [String: GameCenterValue]) async throws {
        switch kind {
        case .achievement:
            _ = try await service.request(.updateGameCenterAchievementLocalizationsV2(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: Self.changedAchievementLocalization(attributes)))
            ))
        case .leaderboard:
            _ = try await service.request(.updateGameCenterLeaderboardLocalizationsV2(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: Self.changedLeaderboardLocalization(attributes)))
            ))
        case .activity:
            _ = try await service.request(.updateGameCenterActivityLocalizationV1(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: Self.changedActivityLocalization(attributes)))
            ))
        }
    }

    func createPicture(of kind: GameCenterKind,
                       file: GameCenterPictureFile,
                       localizationID: String) async throws -> GameCenterPictureUpload {
        switch kind {
        case .achievement:
            let picture = try await service.request(.createGameCenterAchievementImagesV2(requestBody: .init(data: .init(
                attributes: .init(fileName: file.name, fileSize: file.size),
                relationships: .init(localization: .init(data: .init(id: localizationID)))
            ))))
            .data
            return try Self.upload(id: picture.id, operations: picture.attributes?.uploadOperations ?? [])
        case .leaderboard:
            let picture = try await service.request(.createGameCenterLeaderboardImagesV2(requestBody: .init(data: .init(
                attributes: .init(fileName: file.name, fileSize: file.size),
                relationships: .init(localization: .init(data: .init(id: localizationID)))
            ))))
            .data
            return try Self.upload(id: picture.id, operations: picture.attributes?.uploadOperations ?? [])
        case .activity:
            return try await createActivityPicture(
                file,
                relationships: .init(localization: .init(data: .init(id: localizationID)))
            )
        }
    }

    func createDefaultPicture(file: GameCenterPictureFile, versionID: String) async throws -> GameCenterPictureUpload {
        try await createActivityPicture(file, relationships: .init(version: .init(data: .init(id: versionID))))
    }

    func pictureUpload(of kind: GameCenterKind, id: String) async throws -> GameCenterPictureUpload {
        switch kind {
        case .achievement:
            let picture = try await service.request(.getGameCenterAchievementImagesV2(
                id: id,
                fields: [.gameCenterAchievementImages([.uploadOperations])]
            ))
            .data
            return try Self.upload(id: picture.id, operations: picture.attributes?.uploadOperations ?? [])
        case .leaderboard:
            let picture = try await service.request(.getGameCenterLeaderboardImagesV2(
                id: id,
                fields: [.gameCenterLeaderboardImages([.uploadOperations])]
            ))
            .data
            return try Self.upload(id: picture.id, operations: picture.attributes?.uploadOperations ?? [])
        case .activity:
            let picture = try await service.request(.getGameCenterActivityImageV1(
                id: id,
                fields: [.gameCenterActivityImages([.uploadOperations])]
            ))
            .data
            return try Self.upload(id: picture.id, operations: picture.attributes?.uploadOperations ?? [])
        }
    }

    func send(_ bytes: Data, as part: GameCenterPictureUpload.Part) async throws {
        var request = URLRequest(url: part.url)
        request.httpMethod = part.method
        request.httpBody = bytes
        for (name, value) in part.headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        let status = try await (upload(request).1 as? HTTPURLResponse)?.statusCode ?? 0
        guard (200 ... 299).contains(status) else {
            throw GameCenterWriteError.uploadRefused(status: status)
        }
    }

    func markPictureSent(of kind: GameCenterKind, id: String) async throws {
        switch kind {
        case .achievement:
            _ = try await service.request(.updateGameCenterAchievementImagesV2(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: .init(uploaded: true)))
            ))
        case .leaderboard:
            _ = try await service.request(.updateGameCenterLeaderboardImagesV2(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: .init(uploaded: true)))
            ))
        case .activity:
            _ = try await service.request(.updateGameCenterActivityImageV1(
                id: id,
                requestBody: .init(data: .init(id: id, attributes: .init(uploaded: true)))
            ))
        }
    }
}

extension AppStoreConnectGameCenterWriter {
    /// Creates a picture of an activity under a version or a localization.
    private func createActivityPicture(_ file: GameCenterPictureFile,
                                       relationships: GameCenterActivityImageCreateRequest.Data
                                           .Relationships) async throws -> GameCenterPictureUpload {
        let picture = try await service.request(.createGameCenterActivityImageV1(requestBody: .init(data: .init(
            attributes: .init(fileName: file.name, fileSize: file.size),
            relationships: relationships
        ))))
        .data
        return try Self.upload(id: picture.id, operations: picture.attributes?.uploadOperations ?? [])
    }
}

extension AppStoreConnectGameCenterWriter {
    /// Reads the attributes of a step as its request would.
    private static func check(_ step: GameCenterWriteStep) throws {
        switch step {
        case let .createEntry(place, attributes):
            switch place.kind {
            case .achievement:
                _ = try newAchievement(place.vendorIdentifier, attributes)
            case .leaderboard:
                _ = try newLeaderboard(place.vendorIdentifier, attributes)
            case .activity:
                _ = try newActivity(place.vendorIdentifier, attributes)
            }
        case let .updateEntry(place, attributes):
            switch place.kind {
            case .achievement:
                _ = try changedAchievement(attributes)
            case .leaderboard:
                _ = try changedLeaderboard(attributes)
            case .activity:
                _ = try changedActivity(attributes)
            }
        case .createLocalization,
             .updateLocalization:
            try checkLocalization(step)
        case .enableGameCenter,
             .sendPicture,
             .resumePicture,
             .linkLeaderboards:
            break
        }
    }

    /// The same for a step that writes a localization.
    private static func checkLocalization(_ step: GameCenterWriteStep) throws {
        switch step {
        case let .createLocalization(place, attributes):
            switch place.kind {
            case .achievement:
                _ = try newAchievementLocalization(place.locale ?? "", attributes)
            case .leaderboard:
                _ = try newLeaderboardLocalization(place.locale ?? "", attributes)
            case .activity:
                _ = try newActivityLocalization(place.locale ?? "", attributes)
            }
        case let .updateLocalization(place, attributes):
            switch place.kind {
            case .achievement:
                _ = try changedAchievementLocalization(attributes)
            case .leaderboard:
                _ = try changedLeaderboardLocalization(attributes)
            case .activity:
                _ = try changedActivityLocalization(attributes)
            }
        case .enableGameCenter,
             .createEntry,
             .updateEntry,
             .sendPicture,
             .resumePicture,
             .linkLeaderboards:
            break
        }
    }

    private static func newAchievement(_ vendorIdentifier: String,
                                       _ attributes: [String: GameCenterValue]) throws -> GameCenterAchievementV2CreateRequest
        .Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(activityProperties: values.properties("activityProperties"),
                         points: values.required("points", values.integer),
                         referenceName: values.required("referenceName", values.text),
                         repeatable: values.required("repeatable", values.flag),
                         showBeforeEarned: values.required("showBeforeEarned", values.flag),
                         vendorIdentifier: vendorIdentifier)
    }

    /// Without `archived`, which armador never changes.
    private static func changedAchievement(_ attributes: [String: GameCenterValue]) throws -> GameCenterAchievementV2UpdateRequest
        .Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(activityProperties: values.properties("activityProperties"),
                         points: values.integer("points"),
                         referenceName: values.text("referenceName"),
                         repeatable: values.flag("repeatable"),
                         showBeforeEarned: values.flag("showBeforeEarned"))
    }

    private static func newLeaderboard(_ vendorIdentifier: String,
                                       _ attributes: [String: GameCenterValue]) throws -> GameCenterLeaderboardV2CreateRequest
        .Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(activityProperties: values.properties("activityProperties"),
                         defaultFormatter: values.required("defaultFormatter", values.choice),
                         recurrenceDuration: values.text("recurrenceDuration"),
                         recurrenceRule: values.text("recurrenceRule"),
                         recurrenceStartDate: values.date("recurrenceStartDate"),
                         referenceName: values.required("referenceName", values.text),
                         scoreRangeEnd: values.numberText("scoreRangeEnd"),
                         scoreRangeStart: values.numberText("scoreRangeStart"),
                         scoreSortType: values.required("scoreSortType", values.choice),
                         submissionType: values.required("submissionType", values.choice),
                         vendorIdentifier: vendorIdentifier,
                         visibility: values.choice("visibility"))
    }

    /// Without `archived`, which armador never changes.
    private static func changedLeaderboard(_ attributes: [String: GameCenterValue]) throws -> GameCenterLeaderboardV2UpdateRequest
        .Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(activityProperties: values.properties("activityProperties"),
                         defaultFormatter: values.choice("defaultFormatter"),
                         recurrenceDuration: values.text("recurrenceDuration"),
                         recurrenceRule: values.text("recurrenceRule"),
                         recurrenceStartDate: values.date("recurrenceStartDate"),
                         referenceName: values.text("referenceName"),
                         scoreRangeEnd: values.numberText("scoreRangeEnd"),
                         scoreRangeStart: values.numberText("scoreRangeStart"),
                         scoreSortType: values.choice("scoreSortType"),
                         submissionType: values.choice("submissionType"),
                         visibility: values.choice("visibility"))
    }

    private static func newActivity(_ vendorIdentifier: String,
                                    _ attributes: [String: GameCenterValue]) throws -> GameCenterActivityCreateRequest
        .Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(maximumPlayersCount: values.integer("maximumPlayersCount"),
                         minimumPlayersCount: values.integer("minimumPlayersCount"),
                         playStyle: values.choice("playStyle"),
                         properties: values.properties("properties"),
                         referenceName: values.required("referenceName", values.text),
                         supportsPartyCode: values.flag("supportsPartyCode"),
                         vendorIdentifier: vendorIdentifier)
    }

    /// Without `archived`, which armador never changes.
    private static func changedActivity(_ attributes: [String: GameCenterValue]) throws -> GameCenterActivityUpdateRequest
        .Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(maximumPlayersCount: values.integer("maximumPlayersCount"),
                         minimumPlayersCount: values.integer("minimumPlayersCount"),
                         playStyle: values.choice("playStyle"),
                         properties: values.properties("properties"),
                         referenceName: values.text("referenceName"),
                         supportsPartyCode: values.flag("supportsPartyCode"))
    }

    private static func newActivityLocalization(_ locale: String, _ attributes: [String: GameCenterValue]) throws
        -> GameCenterActivityLocalizationCreateRequest.Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(description: values.text("description"),
                         locale: locale,
                         name: values.required("name", values.text))
    }

    private static func changedActivityLocalization(_ attributes: [String: GameCenterValue]) throws
        -> GameCenterActivityLocalizationUpdateRequest.Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(description: values.text("description"), name: values.text("name"))
    }

    private static func newAchievementLocalization(_ locale: String,
                                                   _ attributes: [String: GameCenterValue]) throws
        -> GameCenterAchievementLocalizationV2CreateRequest.Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(afterEarnedDescription: values.required("afterEarnedDescription", values.text),
                         beforeEarnedDescription: values.required("beforeEarnedDescription", values.text),
                         locale: locale,
                         name: values.required("name", values.text))
    }

    private static func changedAchievementLocalization(_ attributes: [String: GameCenterValue]) throws
        -> GameCenterAchievementLocalizationV2UpdateRequest.Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(afterEarnedDescription: values.text("afterEarnedDescription"),
                         beforeEarnedDescription: values.text("beforeEarnedDescription"),
                         name: values.text("name"))
    }

    private static func newLeaderboardLocalization(_ locale: String,
                                                   _ attributes: [String: GameCenterValue]) throws
        -> GameCenterLeaderboardLocalizationV2CreateRequest.Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(description: values.text("description"),
                         formatterOverride: values.choice("formatterOverride"),
                         formatterSuffix: values.text("formatterSuffix"),
                         formatterSuffixSingular: values.text("formatterSuffixSingular"),
                         locale: locale,
                         name: values.required("name", values.text))
    }

    private static func changedLeaderboardLocalization(_ attributes: [String: GameCenterValue]) throws
        -> GameCenterLeaderboardLocalizationV2UpdateRequest.Data.Attributes {
        let values = GameCenterRequestValues(attributes: attributes)
        return try .init(description: values.text("description"),
                         formatterOverride: values.choice("formatterOverride"),
                         formatterSuffix: values.text("formatterSuffix"),
                         formatterSuffixSingular: values.text("formatterSuffixSingular"),
                         name: values.text("name"))
    }

    /// The instructions App Store Connect gives for a picture's bytes. One without an address is an error: the
    /// rest would leave the picture incomplete.
    private static func upload(id: String, operations: [UploadOperation]) throws -> GameCenterPictureUpload {
        try GameCenterPictureUpload(id: id, parts: operations.map { operation in
            guard let method = operation.method, let url = operation.url.flatMap(URL.init(string:)),
                  let offset = operation.offset, let length = operation.length else {
                throw GameCenterWriteError.noUploadInstructions
            }
            let headers = (operation.requestHeaders ?? []).compactMap { header in
                header.name.flatMap { name in header.value.map { (name, $0) } }
            }
            return GameCenterPictureUpload.Part(method: method,
                                                url: url,
                                                offset: offset,
                                                length: length,
                                                headers: Dictionary(headers) { first, _ in first })
        })
    }
}
