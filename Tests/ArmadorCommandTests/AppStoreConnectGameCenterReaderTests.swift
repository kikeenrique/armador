//
//  AppStoreConnectGameCenterReaderTests.swift
//  Armador · ArmadorCommandTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import BagbutikCore
import BagbutikGameCenterModels
import Foundation
import Testing
@testable import armador
#if canImport(CryptoKit)
    import CryptoKit
#else
    import Crypto
#endif
#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

/// The requests the reader sends and what it makes of canned answers; no test here reaches the network.
@Suite("Reading Game Center from App Store Connect")
struct AppStoreConnectGameCenterReaderTests {
    /// Answers each request by its path, with status 404 for one it has no answer for, and keeps what was
    /// asked.
    private actor FakeServer {
        private(set) var requests: [URLRequest] = []
        private let answers: [String: String]

        init(_ answers: [String: String]) {
            self.answers = answers
        }

        func answer(_ request: URLRequest) throws -> (Data, URLResponse) {
            requests.append(request)
            let url = try #require(request.url)
            let page = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems?.first { $0.name == "cursor" }?.value
            let body = answers[url.path + (page.map { "?cursor=\($0)" } ?? "")]
            let missing = #"{"errors":[{"code":"NOT_FOUND","status":"404","title":"none","detail":"none"}]}"#
            let response = try #require(HTTPURLResponse(url: url,
                                                        statusCode: body == nil ? 404 : 200,
                                                        httpVersion: nil,
                                                        headerFields: nil))
            return (Data((body ?? missing).utf8), response)
        }
    }

    private static let detailPath = "/v1/apps/app/gameCenterDetail"
    private static let achievementsPath = "/v1/gameCenterDetails/detail/gameCenterAchievementsV2"
    private static let links = #""links":{"self":"https://example.com"}"#

    private static func reader(_ server: FakeServer) throws -> AppStoreConnectGameCenterReader {
        // A throwaway key: the token signs requests that never leave the process.
        let jwt = try JWT(keyId: "KEY", issuerId: "ISSUER", privateKey: P256.Signing.PrivateKey().pemRepresentation)
        let service = BagbutikService(jwt: jwt) { request, _ in try await server.answer(request) }
        return AppStoreConnectGameCenterReader(service: service, appID: "app")
    }

    /// One page of achievements, each with the versions given as `id: number`.
    private static func achievements(_ entries: [(id: String, versions: [String: Int])], next: String? = nil) -> String {
        let data = entries.map { entry in
            let versions = entry.versions
                .keys
                .sorted()
                .map { #"{"type":"gameCenterAchievementVersions","id":"\#($0)"}"# }
                .joined(separator: ",")
            return """
            {"type":"gameCenterAchievements","id":"\(entry.id)","attributes":{"vendorIdentifier":"com.example.\(entry.id)",
            "referenceName":"\(entry.id)","points":5,"archived":false,"repeatable":false,"showBeforeEarned":true},
            "relationships":{"versions":{"data":[\(versions)]}}}
            """
        }
        let included = entries.flatMap(\.versions).map { id, number in
            #"{"type":"gameCenterAchievementVersions","id":"\#(id)","attributes":{"version":\#(number),"state":"LIVE"}}"#
        }
        let nextLink = next.map { #","next":"\#($0)""# } ?? ""
        return """
        {"data":[\(data.joined(separator: ","))],"included":[\(included.joined(separator: ","))],
        "links":{"self":"https://example.com"\(nextLink)}}
        """
    }

    @Test("an app without a Game Center record reads as not enabled, by a 404 and by a null record",
          arguments: [nil, #"{"data":null,"links":{"self":"https://example.com"}}"#])
    func noDetail(answer: String?) async throws {
        // Given: App Store Connect with no record for the app.
        let server = FakeServer(answer.map { [Self.detailPath: $0] } ?? [:])

        // When/Then: it is no failure.
        #expect(try await Self.reader(server).detail() == nil)
    }

    @Test("the record gives the group and the identifiers the first version of the interface lists")
    func detail() async throws {
        // Given: a record in a group with one entry of each kind.
        let server = FakeServer([Self.detailPath: """
        {"data":{"type":"gameCenterDetails","id":"detail"},\(Self.links),"included":[
        {"type":"gameCenterGroups","id":"g","attributes":{"referenceName":"Group"}},
        {"type":"gameCenterAchievements","id":"a","attributes":{"vendorIdentifier":"com.example.a"}},
        {"type":"gameCenterLeaderboards","id":"l","attributes":{"vendorIdentifier":"com.example.l"}}]}
        """])

        // When: it is read.
        let detail = try await Self.reader(server).detail()

        // Then: all three are there.
        #expect(detail == GameCenterRemoteDetail(id: "detail",
                                                 isInGroup: true,
                                                 firstInterfaceIdentifiers: [
                                                     .achievement: ["com.example.a"], .leaderboard: ["com.example.l"]
                                                 ]))
    }

    @Test("every page of achievements is read, each with its newest version")
    func pages() async throws {
        // Given: two pages, the first entry with two versions.
        let next = "https://api.appstoreconnect.apple.com\(Self.achievementsPath)?cursor=2"
        let server = FakeServer([
            Self.achievementsPath: Self.achievements([(id: "one", versions: ["v1": 1, "v2": 2])], next: next),
            Self.achievementsPath + "?cursor=2": Self.achievements([(id: "two", versions: ["w1": 1])])
        ])

        // When: they are read.
        let entries = try await Self.reader(server).entries(of: .achievement, detailID: "detail")

        // Then: both, with their values.
        #expect(entries.map(\.vendorIdentifier) == ["com.example.one", "com.example.two"])
        #expect(entries.map(\.version?.id) == ["v2", "w1"])
        #expect(entries[0].attributes["points"] == .number(5))
        #expect(entries[0].attributes["activityProperties"] == GameCenterValue.none)
    }

    @Test("a leaderboard, its localization and its picture's state are read, every request a GET")
    func leaderboard() async throws {
        // Given: one leaderboard with one language.
        let listPath = "/v1/gameCenterDetails/detail/gameCenterLeaderboardsV2"
        let localizationsPath = "/v2/gameCenterLeaderboardVersions/v1/localizations"
        let server = FakeServer([
            listPath: """
            {"data":[{"type":"gameCenterLeaderboards","id":"l","attributes":{"vendorIdentifier":"com.example.l",
            "scoreRangeEnd":"100","scoreSortType":"DESC","defaultFormatter":"INTEGER"},
            "relationships":{"versions":{"data":[{"type":"gameCenterLeaderboardVersions","id":"v1"}]}}}],
            "included":[{"type":"gameCenterLeaderboardVersions","id":"v1","attributes":{"version":1}}],\(Self.links)}
            """,
            localizationsPath: """
            {"data":[{"type":"gameCenterLeaderboardLocalizations","id":"t","attributes":{"locale":"it","name":"Migliore"},
            "relationships":{"image":{"data":{"type":"gameCenterLeaderboardImages","id":"i"}}}}],
            "included":[{"type":"gameCenterLeaderboardImages","id":"i",
            "attributes":{"fileSize":7,"assetDeliveryState":{"state":"FAILED"}}}],\(Self.links)}
            """
        ])
        let reader = try Self.reader(server)

        // When: the list and the localizations are read.
        let entry = try #require(try await reader.entries(of: .leaderboard, detailID: "detail").first)
        let localizations = try await reader.localizations(of: .leaderboard, versionID: "v1")

        // Then: the values, the picture, and the two requests.
        #expect(entry.attributes["scoreRangeEnd"] == .number(100))
        #expect(entry.version == GameCenterEntryVersion(id: "v1", number: 1, state: nil))
        #expect(localizations.map(\.locale) == ["it"])
        #expect(localizations[0].attributes["name"] == .text("Migliore"))
        #expect(localizations[0].picture == GameCenterPicture(id: "i", fileSize: 7, deliveryState: "FAILED"))
        #expect([entry.id, localizations[0].id] == ["l", "t"])
        let requests = await server.requests
        #expect(requests.map(\.httpMethod) == ["GET", "GET"])
        #expect(requests.map(\.url?.path) == [listPath, localizationsPath])
    }

    @Test("an achievement's localization is read with its picture")
    func achievementLocalization() async throws {
        // Given: one language, its picture still without a size.
        let server = FakeServer(["/v2/gameCenterAchievementVersions/v1/localizations": """
        {"data":[{"type":"gameCenterAchievementLocalizations","id":"t","attributes":{"locale":"en-GB","name":"First",
        "beforeEarnedDescription":"Win","afterEarnedDescription":"Won"},
        "relationships":{"image":{"data":{"type":"gameCenterAchievementImages","id":"i"}}}}],
        "included":[{"type":"gameCenterAchievementImages","id":"i","attributes":{}}],\(Self.links)}
        """])

        // When: it is read.
        let localizations = try await Self.reader(server).localizations(of: .achievement, versionID: "v1")

        // Then: the texts, and a picture nothing is known of.
        #expect(localizations.map(\.attributes) == [[
            "name": .text("First"), "beforeEarnedDescription": .text("Win"), "afterEarnedDescription": .text("Won")
        ]])
        #expect(localizations[0].picture == GameCenterPicture(id: "i", fileSize: nil))
        #expect(localizations[0].id == "t")
    }

    @Test("an activity is read with its newest version, its links, its texts and its picture, every request a GET")
    func activity() async throws {
        // Given: one activity with two versions, linked to one leaderboard, and its version's parts.
        let listPath = "/v1/gameCenterDetails/detail/gameCenterActivities"
        let versionPath = "/v1/gameCenterActivityVersions/v2"
        let server = FakeServer([
            listPath: """
            {"data":[{"type":"gameCenterActivities","id":"a","attributes":{"vendorIdentifier":"com.example.play",
            "referenceName":"Play","playStyle":"SYNCHRONOUS","maximumPlayersCount":4,"supportsPartyCode":false,
            "archived":false,"properties":{"mode":"level"}},"relationships":{
            "versions":{"data":[{"type":"gameCenterActivityVersions","id":"v2"},{"type":"gameCenterActivityVersions","id":"v1"}]},
            "leaderboardsV2":{"data":[{"type":"gameCenterLeaderboards","id":"l"}],"meta":{"paging":{"total":1,"limit":50}}}}}],
            "included":[{"type":"gameCenterActivityVersions","id":"v1","attributes":{"version":1,"state":"LIVE"}},
            {"type":"gameCenterActivityVersions","id":"v2","attributes":{"version":2,"state":"PREPARE_FOR_SUBMISSION"}},
            {"type":"gameCenterLeaderboards","id":"l","attributes":{"vendorIdentifier":"com.example.best"}}],\(Self.links)}
            """,
            versionPath + "/localizations": """
            {"data":[{"type":"gameCenterActivityLocalizations","id":"t",
            "attributes":{"locale":"en-GB","name":"Play","description":"Play a level"}}],\(Self.links)}
            """,
            versionPath: """
            {"data":{"type":"gameCenterActivityVersions","id":"v2","relationships":{"defaultImage":{"data":
            {"type":"gameCenterActivityImages","id":"i"}}}},"included":[{"type":"gameCenterActivityImages","id":"i",
            "attributes":{"fileSize":7,"assetDeliveryState":{"state":"COMPLETE"}}}],\(Self.links)}
            """
        ])
        let reader = try Self.reader(server)

        // When: all of it is read.
        let entries = try await reader.entries(of: .activity, detailID: "detail")
        let localizations = try await reader.localizations(of: .activity, versionID: "v2")
        let picture = try await reader.defaultPicture(versionID: "v2")

        // Then: the values, and the three requests.
        #expect(entries == [GameCenterEntry(id: "a",
                                            kind: .activity,
                                            vendorIdentifier: "com.example.play",
                                            attributes: [
                                                "archived": .flag(false), "maximumPlayersCount": .number(4),
                                                "minimumPlayersCount": .none, "playStyle": .text("SYNCHRONOUS"),
                                                "properties": .properties(["mode": "level"]), "referenceName": .text("Play"),
                                                "supportsPartyCode": .flag(false)
                                            ],
                                            version: GameCenterEntryVersion(id: "v2", number: 2, state: "PREPARE_FOR_SUBMISSION"),
                                            links: ["com.example.best"])])
        #expect(localizations == [GameCenterLocalization(id: "t", locale: "en-GB", attributes: [
            "description": .text("Play a level"), "name": .text("Play")
        ])])
        #expect(picture == GameCenterPicture(id: "i", fileSize: 7, deliveryState: "COMPLETE"))
        let requests = await server.requests
        #expect(requests.map(\.httpMethod) == ["GET", "GET", "GET"])
        #expect(requests.map(\.url?.path) == [listPath, versionPath + "/localizations", versionPath])
    }

    @Test("an activity version without a picture has none, and links App Store Connect did not give are known to be missing")
    func incompleteActivity() async throws {
        // Given: such a version, and an activity with more links than were given.
        let server = FakeServer([
            "/v1/gameCenterActivityVersions/v1":
                #"{"data":{"type":"gameCenterActivityVersions","id":"v1"},\#(Self.links)}"#,
            "/v1/gameCenterDetails/detail/gameCenterActivities": """
            {"data":[{"type":"gameCenterActivities","id":"a","attributes":{"vendorIdentifier":"com.example.play"},
            "relationships":{"leaderboardsV2":{"data":[],"meta":{"paging":{"total":51,"limit":50}}}}}],\(Self.links)}
            """
        ])
        let reader = try Self.reader(server)

        // When/Then: both are told apart from a failure and from no links.
        #expect(try await reader.defaultPicture(versionID: "v1") == nil)
        #expect(try await reader.entries(of: .activity, detailID: "detail").map(\.hasUnreadLinks) == [true])
    }

    @Test("a refused request is a failure, never an empty list")
    func failure() async throws {
        // Given: no answer for the list.
        let reader = try Self.reader(FakeServer([:]))

        // When/Then: the read fails.
        await #expect(throws: ServiceError.self) { try await reader.entries(of: .achievement, detailID: "detail") }
    }
}
