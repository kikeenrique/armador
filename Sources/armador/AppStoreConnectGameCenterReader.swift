//
//  AppStoreConnectGameCenterReader.swift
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

/// Reads an app's Game Center resources through Bagbutik, with GET requests only.
///
/// It reads the second version of Apple's interface, where an entry's localizations and pictures belong to a
/// version of the entry; Apple marks the first one's lists as deprecated. Apple's pages do not say that the
/// second one lists every entry the first one made, so the vendor identifiers of the first are read too, in
/// the one request for the app's Game Center record. Activities have one interface, the first.
struct AppStoreConnectGameCenterReader: GameCenterRemoteReader {
    /// The most entries or localizations App Store Connect puts on a page.
    private static let pageLimit = 200
    /// The most related resources App Store Connect includes with one.
    private static let includedLimit = 50

    let service: BagbutikService
    let appID: String

    func detail() async throws -> GameCenterRemoteDetail? {
        let response: GameCenterDetailResponse
        do {
            response = try await service.request(.getGameCenterDetailForAppV1(
                id: appID,
                fields: [
                    .gameCenterDetails([.gameCenterGroup, .gameCenterAchievements, .gameCenterLeaderboards]),
                    .gameCenterGroups([.referenceName]),
                    .gameCenterAchievements([.vendorIdentifier]),
                    .gameCenterLeaderboards([.vendorIdentifier])
                ],
                includes: [.gameCenterGroup, .gameCenterAchievements, .gameCenterLeaderboards],
                limits: [.gameCenterAchievements(Self.includedLimit), .gameCenterLeaderboards(Self.includedLimit)]
            ))
        } catch ServiceError.notFound {
            return nil
        } catch let DecodingError.valueNotFound(_, context) where context.codingPath.map(\.stringValue) == ["data"] {
            // An answer whose `data` is null: the relationship is there and holds no record.
            return nil
        }
        var isInGroup = false
        var identifiers: [GameCenterKind: Set<String>] = [:]
        for included in response.included ?? [] {
            if case .gameCenterGroup = included {
                isInGroup = true
            } else if case let .gameCenterAchievement(achievement) = included,
                      let identifier = achievement.attributes?.vendorIdentifier {
                identifiers[.achievement, default: []].insert(identifier)
            } else if case let .gameCenterLeaderboard(leaderboard) = included,
                      let identifier = leaderboard.attributes?.vendorIdentifier {
                identifiers[.leaderboard, default: []].insert(identifier)
            }
        }
        return GameCenterRemoteDetail(id: response.data.id, isInGroup: isInGroup, firstInterfaceIdentifiers: identifiers)
    }

    func entries(of kind: GameCenterKind, detailID: String) async throws -> [GameCenterEntry] {
        switch kind {
        case .achievement:
            try await achievements(detailID: detailID)
        case .leaderboard:
            try await leaderboards(detailID: detailID)
        case .activity:
            try await activities(detailID: detailID)
        }
    }

    func localizations(of kind: GameCenterKind, versionID: String) async throws -> [GameCenterLocalization] {
        switch kind {
        case .achievement:
            try await achievementLocalizations(versionID: versionID)
        case .leaderboard:
            try await leaderboardLocalizations(versionID: versionID)
        case .activity:
            try await activityLocalizations(versionID: versionID)
        }
    }

    func defaultPicture(versionID: String) async throws -> GameCenterPicture? {
        // The version with its picture, not the picture's own address, whose answer for none is not known.
        try await service.request(.getGameCenterActivityVersionV1(
            id: versionID,
            fields: [
                .gameCenterActivityVersions([.defaultImage]),
                .gameCenterActivityImages([.assetDeliveryState, .fileSize])
            ],
            includes: [.defaultImage]
        ))
        .getDefaultImage()
        .map {
            GameCenterPicture(id: $0.id,
                              fileSize: $0.attributes?.fileSize,
                              deliveryState: $0.attributes?.assetDeliveryState?.state?.rawValue)
        }
    }

    private func achievements(detailID: String) async throws -> [GameCenterEntry] {
        let pages = try await service.requestAllPages(.listGameCenterAchievementsV2ForGameCenterDetailV1(
            id: detailID,
            fields: [
                .gameCenterAchievements([
                    .activityProperties, .archived, .points, .referenceName, .repeatable, .showBeforeEarned,
                    .vendorIdentifier, .versions
                ]),
                .gameCenterAchievementVersions([.state, .version])
            ],
            includes: [.versions],
            limits: [.limit(Self.pageLimit), .versions(Self.includedLimit)]
        ))
        .responses
        return pages.flatMap { page in
            page.data.compactMap { achievement in
                guard let attributes = achievement.attributes, let identifier = attributes.vendorIdentifier else {
                    return nil
                }
                let versions = page.getVersions(for: achievement).map {
                    GameCenterEntryVersion(id: $0.id,
                                           number: $0.attributes?.version ?? 0,
                                           state: $0.attributes?.state?.rawValue)
                }
                return GameCenterEntry(id: achievement.id,
                                       kind: .achievement,
                                       vendorIdentifier: identifier,
                                       attributes: [
                                           "activityProperties": Self.properties(attributes.activityProperties),
                                           "archived": Self.flag(attributes.archived),
                                           "points": attributes.points.map { .number(Decimal($0)) } ?? .none,
                                           "referenceName": Self.text(attributes.referenceName),
                                           "repeatable": Self.flag(attributes.repeatable),
                                           "showBeforeEarned": Self.flag(attributes.showBeforeEarned)
                                       ],
                                       version: versions.max { $0.number < $1.number })
            }
        }
    }

    private func leaderboards(detailID: String) async throws -> [GameCenterEntry] {
        let pages = try await service.requestAllPages(.listGameCenterLeaderboardsV2ForGameCenterDetailV1(
            id: detailID,
            fields: [
                .gameCenterLeaderboards([
                    .activityProperties, .archived, .defaultFormatter, .recurrenceDuration, .recurrenceRule,
                    .recurrenceStartDate, .referenceName, .scoreRangeEnd, .scoreRangeStart, .scoreSortType,
                    .submissionType, .vendorIdentifier, .versions, .visibility
                ]),
                .gameCenterLeaderboardVersions([.state, .version])
            ],
            includes: [.versions],
            limits: [.limit(Self.pageLimit), .versions(Self.includedLimit)]
        ))
        .responses
        return pages.flatMap { page in
            page.data.compactMap { leaderboard in
                guard let attributes = leaderboard.attributes, let identifier = attributes.vendorIdentifier else {
                    return nil
                }
                let versions = page.getVersions(for: leaderboard).map {
                    GameCenterEntryVersion(id: $0.id,
                                           number: $0.attributes?.version ?? 0,
                                           state: $0.attributes?.state?.rawValue)
                }
                return GameCenterEntry(id: leaderboard.id,
                                       kind: .leaderboard,
                                       vendorIdentifier: identifier,
                                       attributes: Self.values(of: attributes),
                                       version: versions.max { $0.number < $1.number })
            }
        }
    }

    /// The activities, each with the leaderboards it is linked to: no request lists the links alone, so they come
    /// included, as many as App Store Connect includes.
    private func activities(detailID: String) async throws -> [GameCenterEntry] {
        let pages = try await service.requestAllPages(.listGameCenterActivitiesForGameCenterDetailV1(
            id: detailID,
            fields: [
                .gameCenterActivities([
                    .archived, .leaderboardsV2, .maximumPlayersCount, .minimumPlayersCount, .playStyle, .properties,
                    .referenceName, .supportsPartyCode, .vendorIdentifier, .versions
                ]),
                .gameCenterActivityVersions([.state, .version]),
                .gameCenterLeaderboards([.vendorIdentifier])
            ],
            includes: [.leaderboardsV2, .versions],
            limits: [.leaderboardsV2(Self.includedLimit), .limit(Self.pageLimit), .versions(Self.includedLimit)]
        ))
        .responses
        return pages.flatMap { page in
            page.data.compactMap { activity in
                guard let attributes = activity.attributes, let identifier = attributes.vendorIdentifier else {
                    return nil
                }
                let versions = page.getVersions(for: activity).map {
                    GameCenterEntryVersion(id: $0.id,
                                           number: $0.attributes?.version ?? 0,
                                           state: $0.attributes?.state?.rawValue)
                }
                let links = page.getLeaderboardsV2(for: activity).compactMap(\.attributes?.vendorIdentifier)
                let linkage = activity.relationships?.leaderboardsV2
                let count = linkage?.meta?.paging.total ?? linkage?.data?.count ?? 0
                return GameCenterEntry(id: activity.id,
                                       kind: .activity,
                                       vendorIdentifier: identifier,
                                       attributes: Self.values(of: attributes),
                                       version: versions.max { $0.number < $1.number },
                                       links: links.sorted(),
                                       hasUnreadLinks: links.count < count)
            }
        }
    }
}

extension AppStoreConnectGameCenterReader {
    private func achievementLocalizations(versionID: String) async throws -> [GameCenterLocalization] {
        let pages = try await service.requestAllPages(.listLocalizationsForGameCenterAchievementVersionsV2(
            id: versionID,
            fields: [
                .gameCenterAchievementLocalizations([.afterEarnedDescription, .beforeEarnedDescription, .image, .locale, .name]),
                .gameCenterAchievementImages([.assetDeliveryState, .fileSize])
            ],
            includes: [.image],
            limit: Self.pageLimit
        ))
        .responses
        return pages.flatMap { page in
            page.data.compactMap { localization in
                guard let attributes = localization.attributes, let locale = attributes.locale else {
                    return nil
                }
                let picture = page.getImage(for: localization).map {
                    GameCenterPicture(id: $0.id,
                                      fileSize: $0.attributes?.fileSize,
                                      deliveryState: $0.attributes?.assetDeliveryState?.state?.rawValue)
                }
                return GameCenterLocalization(id: localization.id,
                                              locale: locale,
                                              attributes: [
                                                  "afterEarnedDescription": Self.text(attributes.afterEarnedDescription),
                                                  "beforeEarnedDescription": Self.text(attributes.beforeEarnedDescription),
                                                  "name": Self.text(attributes.name)
                                              ],
                                              picture: picture)
            }
        }
    }

    private func leaderboardLocalizations(versionID: String) async throws -> [GameCenterLocalization] {
        let pages = try await service.requestAllPages(.listLocalizationsForGameCenterLeaderboardVersionsV2(
            id: versionID,
            fields: [
                .gameCenterLeaderboardLocalizations([
                    .description, .formatterOverride, .formatterSuffix, .formatterSuffixSingular, .image, .locale, .name
                ]),
                .gameCenterLeaderboardImages([.assetDeliveryState, .fileSize])
            ],
            includes: [.image],
            limit: Self.pageLimit
        ))
        .responses
        return pages.flatMap { page in
            page.data.compactMap { localization in
                guard let attributes = localization.attributes, let locale = attributes.locale else {
                    return nil
                }
                let picture = page.getImage(for: localization).map {
                    GameCenterPicture(id: $0.id,
                                      fileSize: $0.attributes?.fileSize,
                                      deliveryState: $0.attributes?.assetDeliveryState?.state?.rawValue)
                }
                return GameCenterLocalization(id: localization.id,
                                              locale: locale,
                                              attributes: [
                                                  "description": Self.text(attributes.description),
                                                  "formatterOverride": Self.text(attributes.formatterOverride?.rawValue),
                                                  "formatterSuffix": Self.text(attributes.formatterSuffix),
                                                  "formatterSuffixSingular": Self.text(attributes.formatterSuffixSingular),
                                                  "name": Self.text(attributes.name)
                                              ],
                                              picture: picture)
            }
        }
    }

    /// Without the pictures an activity may have by language, which the comparison leaves out.
    private func activityLocalizations(versionID: String) async throws -> [GameCenterLocalization] {
        try await service.requestAllPages(.listLocalizationsForGameCenterActivityVersionV1(
            id: versionID,
            fields: [.gameCenterActivityLocalizations([.description, .locale, .name])],
            limit: Self.pageLimit
        ))
        .data
        .compactMap { localization in
            localization.attributes?.locale.map { locale in
                GameCenterLocalization(id: localization.id,
                                       locale: locale,
                                       attributes: [
                                           "description": Self.text(localization.attributes?.description),
                                           "name": Self.text(localization.attributes?.name)
                                       ])
            }
        }
    }
}

extension AppStoreConnectGameCenterReader {
    private static func values(of attributes: GameCenterActivity.Attributes) -> [String: GameCenterValue] {
        [
            "archived": flag(attributes.archived),
            "maximumPlayersCount": attributes.maximumPlayersCount.map { .number(Decimal($0)) } ?? .none,
            "minimumPlayersCount": attributes.minimumPlayersCount.map { .number(Decimal($0)) } ?? .none,
            "playStyle": text(attributes.playStyle?.rawValue),
            "properties": properties(attributes.properties),
            "referenceName": text(attributes.referenceName),
            "supportsPartyCode": flag(attributes.supportsPartyCode)
        ]
    }

    private static func values(of attributes: GameCenterLeaderboardV2.Attributes) -> [String: GameCenterValue] {
        [
            "activityProperties": properties(attributes.activityProperties),
            "archived": flag(attributes.archived),
            "defaultFormatter": text(attributes.defaultFormatter?.rawValue),
            "recurrenceDuration": text(attributes.recurrenceDuration),
            "recurrenceRule": text(attributes.recurrenceRule),
            "recurrenceStartDate": attributes.recurrenceStartDate.map(GameCenterValue.date) ?? .none,
            "referenceName": text(attributes.referenceName),
            "scoreRangeEnd": text(attributes.scoreRangeEnd).normalized(as: .number),
            "scoreRangeStart": text(attributes.scoreRangeStart).normalized(as: .number),
            "scoreSortType": text(attributes.scoreSortType?.rawValue),
            "submissionType": text(attributes.submissionType?.rawValue),
            "visibility": text(attributes.visibility?.rawValue)
        ]
    }

    private static func text(_ text: String?) -> GameCenterValue {
        text.map(GameCenterValue.text) ?? .none
    }

    private static func flag(_ flag: Bool?) -> GameCenterValue {
        flag.map(GameCenterValue.flag) ?? .none
    }

    // swiftlint:disable:next discouraged_optional_collection - the library's attribute is optional
    private static func properties(_ properties: [String: String]?) -> GameCenterValue {
        properties.map(GameCenterValue.properties) ?? .none
    }
}
