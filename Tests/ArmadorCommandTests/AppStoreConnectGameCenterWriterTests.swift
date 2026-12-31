//
//  AppStoreConnectGameCenterWriterTests.swift
//  Armador · ArmadorCommandTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import BagbutikAppStoreModels
import BagbutikCore
import BagbutikGameCenterModels
import BagbutikModelsShared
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

/// The requests the writer sends and what it makes of canned answers; no test here reaches the network.
@Suite("Writing Game Center to App Store Connect")
struct AppStoreConnectGameCenterWriterTests {
    /// Answers every request with one body and status, and keeps what was sent.
    private actor FakeServer {
        private(set) var requests: [URLRequest] = []
        private let body: String
        private let status: Int
        private let headers: [String: String]

        init(_ body: String, status: Int = 200, headers: [String: String] = [:]) {
            self.body = body
            self.status = status
            self.headers = headers
        }

        func answer(_ request: URLRequest) throws -> (Data, URLResponse) {
            requests.append(request)
            let url = try #require(request.url)
            let response = try #require(HTTPURLResponse(url: url, statusCode: status, httpVersion: nil, headerFields: headers))
            return (Data(body.utf8), response)
        }
    }

    private static let links = #""links":{"self":"https://example.com"}"#
    private static let achievement = GameCenterPlace(kind: .achievement, vendorIdentifier: "com.example.game.first")
    private static let leaderboard = GameCenterPlace(kind: .leaderboard, vendorIdentifier: "com.example.game.best")

    /// What the names of the interface's resources of `kind` start with, and its version.
    private static func names(_ kind: GameCenterKind) -> (prefix: String, version: String) {
        switch kind {
        case .achievement:
            ("gameCenterAchievement", "v2")
        case .leaderboard:
            ("gameCenterLeaderboard", "v2")
        case .activity:
            ("gameCenterActivity", "v1")
        }
    }

    /// An answer holding one resource, with nothing but its id and `attributes`.
    private static func answer(_ type: String, attributes: String = "{}") -> String {
        #"{"data":{"type":"\#(type)","id":"new","attributes":\#(attributes)},\#(links)}"#
    }

    /// A writer that goes through the command's own transport, so its log judges each request too.
    private static func writer(_ server: FakeServer,
                               log: WritingRequestLog = WritingRequestLog()) throws -> AppStoreConnectGameCenterWriter {
        // A throwaway key: the token signs requests that never leave the process.
        let jwt = try JWT(keyId: "KEY", issuerId: "ISSUER", privateKey: P256.Signing.PrivateKey().pemRepresentation)
        let transport = GameCenterTransport(log: log) { request, _ in try await server.answer(request) }
        let service = BagbutikService(jwt: jwt) { request, delegate in try await transport.api(request, delegate: delegate) }
        return AppStoreConnectGameCenterWriter(service: service, appID: "app") { try await transport.upload($0) }
    }

    /// The method, the path and the body of the one request `server` got, the body with its keys sorted.
    private static func sent(_ server: FakeServer) async throws -> (line: String, body: String) {
        let requests = await server.requests
        try #require(requests.count == 1)
        let object = try JSONSerialization.jsonObject(with: requests[0].httpBody ?? Data("{}".utf8))
        let body = try JSONSerialization.data(withJSONObject: object, options: [.sortedKeys, .withoutEscapingSlashes])
        return ("\(requests[0].httpMethod ?? "") \(requests[0].url?.path ?? "")", String(bytes: body, encoding: .utf8) ?? "")
    }

    @Test("enabling Game Center names the app")
    func enable() async throws {
        // Given: an App Store Connect that agrees.
        let server = FakeServer(Self.answer("gameCenterDetails"))

        // When: Game Center is enabled.
        let id = try await Self.writer(server).enableGameCenter()

        // Then: the record's id comes back, and the request is the one Apple describes.
        #expect(id == "new")
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v1/gameCenterDetails")
        #expect(body
            == #"{"data":{"relationships":{"app":{"data":{"id":"app","type":"apps"}}},"type":"gameCenterDetails"}}"#)
    }

    @Test("an achievement is created together with a first version, both naming each other")
    func createAchievement() async throws {
        // Given: an answer that names the version.
        let server = FakeServer("""
        {"data":{"type":"gameCenterAchievements","id":"new","relationships":{"versions":{"data":[
        {"type":"gameCenterAchievementVersions","id":"v1"}]}}},\(Self.links)}
        """)

        // When: it is created.
        let attributes: [String: GameCenterValue] = [
            "points": .number(5), "referenceName": .text("First"), "repeatable": .flag(false), "showBeforeEarned": .flag(true)
        ]
        let created = try await Self.writer(server).createEntry(Self.achievement, attributes: attributes, detailID: "detail")

        // Then: both ids, and the whole request.
        #expect(created == GameCenterCreatedEntry(id: "new", versionID: "v1"))
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v2/gameCenterAchievements")
        #expect(body == #"{"data":{"attributes":{"points":5,"referenceName":"First","repeatable":false,"#
            + #""showBeforeEarned":true,"vendorIdentifier":"com.example.game.first"},"#
            + #""relationships":{"gameCenterDetail":{"data":{"id":"detail","type":"gameCenterDetails"}},"#
            + #""versions":{"data":[{"id":"${version}","type":"gameCenterAchievementVersions"}]}},"#
            + #""type":"gameCenterAchievements"},"included":[{"id":"${version}","type":"gameCenterAchievementVersions"}]}"#)
    }

    @Test("a leaderboard is created with its range as text and its date, and an answer without the version says so")
    func createLeaderboard() async throws {
        // Given: an answer with the entry alone.
        let server = FakeServer(Self.answer("gameCenterLeaderboards"))

        // When: a recurring leaderboard is created.
        let attributes: [String: GameCenterValue] = [
            "defaultFormatter": .text("INTEGER"), "referenceName": .text("Best"), "scoreSortType": .text("DESC"),
            "submissionType": .text("BEST_SCORE"), "scoreRangeEnd": .number(100), "visibility": .text("SHOW_FOR_ALL"),
            "recurrenceStartDate": .text("2030-01-02T03:04:05Z"), "recurrenceDuration": .text("P1D")
        ]
        let created = try await Self.writer(server).createEntry(Self.leaderboard, attributes: attributes, detailID: "detail")

        // Then: the version is left to be asked for, and the values are in the interface's forms.
        #expect(created == GameCenterCreatedEntry(id: "new", versionID: nil))
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v2/gameCenterLeaderboards")
        #expect(body.contains(#""scoreRangeEnd":"100""#))
        #expect(body.contains(#""recurrenceStartDate":"2030-01-02T03:04:05Z""#))
        #expect(body.contains(#""visibility":"SHOW_FOR_ALL""#))
    }

    @Test("the newest version of an entry is asked for", arguments: GameCenterKind.allCases)
    func newestVersion(kind: GameCenterKind) async throws {
        // Given: two versions, the newer one second.
        let (prefix, version) = Self.names(kind)
        let entries = kind == .activity ? "gameCenterActivities" : "\(prefix)s"
        let type = "\(prefix)Versions"
        let server = FakeServer("""
        {"data":[{"type":"\(type)","id":"v1","attributes":{"version":1}},
        {"type":"\(type)","id":"v2","attributes":{"version":2}}],\(Self.links)}
        """)

        // When/Then: the newer one is taken, in one GET.
        #expect(try await Self.writer(server).newestVersionID(of: kind, entryID: "entry") == "v2")
        let line = try await Self.sent(server).line
        #expect(line == "GET /\(version)/\(entries)/entry/versions")
    }

    @Test("a change sends the attributes given and no other", arguments: [
        (GameCenterKind.achievement, false, "points", GameCenterValue.number(7),
         #"PATCH /v2/gameCenterAchievements/x {"points":7} gameCenterAchievements"#),
        (.leaderboard, false, "scoreRangeStart", .number(7),
         #"PATCH /v2/gameCenterLeaderboards/x {"scoreRangeStart":"7"} gameCenterLeaderboards"#),
        (.leaderboard, false, "activityProperties", .properties(["mode": "level"]),
         #"PATCH /v2/gameCenterLeaderboards/x {"activityProperties":{"mode":"level"}} gameCenterLeaderboards"#),
        (.achievement, true, "name", .text("N"),
         #"PATCH /v2/gameCenterAchievementLocalizations/x {"name":"N"} gameCenterAchievementLocalizations"#),
        (.leaderboard, true, "formatterSuffix", .text("pt"),
         #"PATCH /v2/gameCenterLeaderboardLocalizations/x {"formatterSuffix":"pt"} gameCenterLeaderboardLocalizations"#),
        (.activity, false, "playStyle", .text("SYNCHRONOUS"),
         #"PATCH /v1/gameCenterActivities/x {"playStyle":"SYNCHRONOUS"} gameCenterActivities"#),
        (.activity, true, "description", .text("D"),
         #"PATCH /v1/gameCenterActivityLocalizations/x {"description":"D"} gameCenterActivityLocalizations"#)
    ])
    func update(kind: GameCenterKind, isLocalization: Bool, name: String, value: GameCenterValue, expected: String) async throws {
        // Given: an App Store Connect that agrees.
        let parts = expected.split(separator: " ").map(String.init)
        let server = FakeServer(Self.answer(parts[3]))

        // When: one attribute is changed.
        if isLocalization {
            try await Self.writer(server).updateLocalization(of: kind, id: "x", attributes: [name: value])
        } else {
            try await Self.writer(server).updateEntry(of: kind, id: "x", attributes: [name: value])
        }

        // Then: the request holds it alone.
        let (line, body) = try await Self.sent(server)
        #expect(line == "\(parts[0]) \(parts[1])")
        #expect(body == #"{"data":{"attributes":\#(parts[2]),"id":"x","type":"\#(parts[3])"}}"#)
    }

    @Test("a localization is created under the version", arguments: GameCenterKind.allCases)
    func createLocalization(kind: GameCenterKind) async throws {
        // Given: an App Store Connect that agrees.
        let (prefix, version) = Self.names(kind)
        let server = FakeServer(Self.answer("\(prefix)Localizations"))

        // When: a language is created.
        let attributes: [String: GameCenterValue] = [
            "name": .text("N"), "beforeEarnedDescription": .text("B"), "afterEarnedDescription": .text("A")
        ]
        let id = try await Self.writer(server)
            .createLocalization(of: kind, locale: "en-GB", attributes: attributes, versionID: "v1")

        // Then: its id comes back, and the request names the locale and the version.
        #expect(id == "new")
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /\(version)/\(prefix)Localizations")
        #expect(body.contains(#""locale":"en-GB""#))
        #expect(body.contains(#""relationships":{"version":{"data":{"id":"v1","type":"\#(prefix)Versions"}}}"#))
    }

    @Test("a picture is created with its name and size, and the answer says how to send it", arguments: GameCenterKind.allCases)
    func createPicture(kind: GameCenterKind) async throws {
        // Given: an answer in the shape of Apple's page on uploading.
        let (prefix, version) = Self.names(kind)
        let server = FakeServer(Self.answer("\(prefix)Images", attributes: """
        {"fileSize":10,"assetDeliveryState":{"state":"AWAITING_UPLOAD"},"uploadOperations":[{"method":"PUT",
        "url":"https://upload.example.com/a?part=1","length":10,"offset":0,
        "requestHeaders":[{"name":"Content-Type","value":"image/png"}]}]}
        """))

        // When: it is created, and when a waiting one is asked for.
        let file = GameCenterPictureFile(path: "en-GB/first.png", size: 10)
        let created = try await Self.writer(server).createPicture(of: kind, file: file, localizationID: "text")
        let (line, body) = try await Self.sent(server)
        let waiting = try await Self.writer(server).pictureUpload(of: kind, id: "new")

        // Then: the request, and the same instructions both times.
        #expect(line == "POST /\(version)/\(prefix)Images")
        #expect(body.contains(#""attributes":{"fileName":"first.png","fileSize":10}"#))
        #expect(body.contains(#""localization":{"data":{"id":"text","type":"\#(prefix)Localizations"}}"#))
        let url = try #require(URL(string: "https://upload.example.com/a?part=1"))
        #expect(created == GameCenterPictureUpload(id: "new", parts: [
            .init(method: "PUT", url: url, offset: 0, length: 10, headers: ["Content-Type": "image/png"])
        ]))
        #expect(waiting == created)
        #expect(await server.requests.last?.httpMethod == "GET")
        #expect(await server.requests.last?.url?.path == "/\(version)/\(prefix)Images/new")
    }

    @Test("the bytes go to the address given, with its headers and without the token")
    func sendBytes() async throws {
        // Given: one part.
        let server = FakeServer("")
        let log = WritingRequestLog()
        let url = try #require(URL(string: "https://upload.example.com/a?part=1"))
        let part = GameCenterPictureUpload.Part(method: "PUT",
                                                url: url,
                                                offset: 0,
                                                length: 3,
                                                headers: ["Content-Type": "image/png"])

        // When: it is sent.
        try await Self.writer(server, log: log).send(Data([1, 2, 3]), as: part)

        // Then: the request is as the instructions say, and is counted apart.
        let request = try #require(await server.requests.first)
        #expect(request.httpMethod == "PUT")
        #expect(request.url == url)
        #expect(request.httpBody == Data([1, 2, 3]))
        #expect(request.allHTTPHeaderFields == ["Content-Type": "image/png"])
        #expect(await log.uploads == 1)
        #expect(await log.counts.isEmpty)
    }

    @Test("bytes the host refuses are a failure")
    func refusedBytes() async throws {
        // Given: a host whose address has expired.
        let writer = try Self.writer(FakeServer("", status: 403))
        let url = try #require(URL(string: "https://upload.example.com/a"))

        // When/Then: the status is told.
        await #expect(throws: GameCenterWriteError.uploadRefused(status: 403)) {
            try await writer.send(Data([1]), as: .init(method: "PUT", url: url, offset: 0, length: 1))
        }
    }

    @Test("a picture is marked as sent", arguments: GameCenterKind.allCases)
    func markSent(kind: GameCenterKind) async throws {
        // Given: an App Store Connect that agrees.
        let (prefix, version) = Self.names(kind)
        let type = "\(prefix)Images"
        let server = FakeServer(Self.answer(type))

        // When: it is marked.
        try await Self.writer(server).markPictureSent(of: kind, id: "x")

        // Then: the request says that and nothing else: the interface takes no checksum here.
        let (line, body) = try await Self.sent(server)
        #expect(line == "PATCH /\(version)/\(type)/x")
        #expect(body == #"{"data":{"attributes":{"uploaded":true},"id":"x","type":"\#(type)"}}"#)
    }

    @Test("an answer 429 is told apart, with the time its header gives", arguments: [
        (["Retry-After": "30"], 30), (["X-Rate-Limit": "user-hour-lim:3500;user-hour-rem:0;"], nil)
    ] as [([String: String], Int?)])
    func requestLimit(headers: [String: String], seconds: Int?) async {
        // Given: an App Store Connect at its limit.
        let server = FakeServer(#"{"errors":[]}"#, status: 429, headers: headers)

        // When/Then: the error holds the time, or that there is none.
        let error = await #expect(throws: RequestLimitError.self) { try await Self.writer(server).enableGameCenter() }
        #expect(error?.retryAfter == seconds)
    }

    @Test("a value the interface does not know is found before anything is sent")
    func unusableValue() {
        // Given: a file with a formatter that does not exist and points that are no whole number.
        let entries = [
            GameCenterEntry(kind: .achievement, vendorIdentifier: "com.example.game.first", attributes: [
                "points": .number(2.5), "referenceName": .text("First"), "repeatable": .flag(false),
                "showBeforeEarned": .flag(true)
            ]),
            GameCenterEntry(kind: .leaderboard, vendorIdentifier: "com.example.game.best", attributes: [
                "defaultFormatter": .text("ROMAN"), "referenceName": .text("Best"), "scoreSortType": .text("DESC"),
                "submissionType": .text("BEST_SCORE")
            ])
        ]
        let comparison = GameCenterComparison(bundle: GameCenterBundle(entries: entries), remote: .disabled)

        // When: the plan is checked.
        let problems = AppStoreConnectGameCenterWriter.problems(in: GameCenterPlan(comparison: comparison))

        // Then: both are told.
        #expect(problems == [
            "create entry: achievement com.example.game.first: points 2.5 is not a value App Store Connect takes",
            "create entry: leaderboard com.example.game.best: defaultFormatter \"ROMAN\" is not a value App Store Connect takes"
        ])
    }

    @Test("the states armador writes in, and those of a picture, are ones the library names")
    func states() {
        // Given/When/Then: each name reads as the library's.
        #expect(GameCenterEntryVersion.editableStates.allSatisfy { GameCenterVersionState(rawValue: $0) != nil })
        let pictureStates = [
            GameCenterPicture.processedState, GameCenterPicture.waitingState,
            GameCenterPicture.processingState, GameCenterPicture.failedState
        ]
        #expect(Set(pictureStates) == Set(AppMediaAssetState.State.allCases.map(\.rawValue)))
    }
}

extension AppStoreConnectGameCenterWriterTests {
    @Test("an activity is created together with a first version, both naming each other")
    func createActivity() async throws {
        // Given: an answer that names the version.
        let server = FakeServer("""
        {"data":{"type":"gameCenterActivities","id":"new","relationships":{"versions":{"data":[
        {"type":"gameCenterActivityVersions","id":"v1"}]}}},\(Self.links)}
        """)

        // When: it is created.
        let attributes: [String: GameCenterValue] = [
            "referenceName": .text("Play"), "supportsPartyCode": .flag(false), "maximumPlayersCount": .number(4),
            "properties": .properties(["mode": "level"])
        ]
        let place = GameCenterPlace(kind: .activity, vendorIdentifier: "com.example.game.play")
        let created = try await Self.writer(server).createEntry(place, attributes: attributes, detailID: "detail")

        // Then: both ids, and the whole request.
        #expect(created == GameCenterCreatedEntry(id: "new", versionID: "v1"))
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v1/gameCenterActivities")
        #expect(body == #"{"data":{"attributes":{"maximumPlayersCount":4,"properties":{"mode":"level"},"#
            + #""referenceName":"Play","supportsPartyCode":false,"vendorIdentifier":"com.example.game.play"},"#
            + #""relationships":{"gameCenterDetail":{"data":{"id":"detail","type":"gameCenterDetails"}},"#
            + #""versions":{"data":[{"id":"${version}","type":"gameCenterActivityVersions"}]}},"#
            + #""type":"gameCenterActivities"},"included":[{"id":"${version}","type":"gameCenterActivityVersions"}]}"#)
    }

    @Test("a version is created under an activity that has none")
    func createActivityVersion() async throws {
        // Given: an App Store Connect that agrees.
        let server = FakeServer(Self.answer("gameCenterActivityVersions"))

        // When: the version is created.
        let id = try await Self.writer(server).createActivityVersion(activityID: "play")

        // Then: its id comes back, and the request names the activity.
        #expect(id == "new")
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v1/gameCenterActivityVersions")
        #expect(body == #"{"data":{"relationships":{"activity":{"data":{"id":"play","type":"gameCenterActivities"}}},"#
            + #""type":"gameCenterActivityVersions"}}"#)
    }

    @Test("the links of an activity are added by one POST on the relationship, answered without a body")
    func link() async throws {
        // Given: an App Store Connect that answers 204.
        let server = FakeServer("", status: 204)

        // When: two leaderboards are linked.
        try await Self.writer(server).link(activityID: "play", leaderboardIDs: ["l1", "l2"])

        // Then: the request names both.
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v1/gameCenterActivities/play/relationships/leaderboardsV2")
        #expect(body == #"{"data":[{"id":"l1","type":"gameCenterLeaderboards"},{"id":"l2","type":"gameCenterLeaderboards"}]}"#)
    }

    @Test("the default picture of an activity is created under its version")
    func createDefaultPicture() async throws {
        // Given: an answer that says how to send it.
        let server = FakeServer(Self.answer("gameCenterActivityImages", attributes: """
        {"uploadOperations":[{"method":"PUT","url":"https://upload.example.com/a","length":10,"offset":0}]}
        """))

        // When: it is created.
        let file = GameCenterPictureFile(path: "play.png", size: 10)
        let upload = try await Self.writer(server).createDefaultPicture(file: file, versionID: "v1")

        // Then: the request names the version and no localization.
        #expect(upload.id == "new")
        #expect(upload.parts.count == 1)
        let (line, body) = try await Self.sent(server)
        #expect(line == "POST /v1/gameCenterActivityImages")
        #expect(body == #"{"data":{"attributes":{"fileName":"play.png","fileSize":10},"relationships":{"version":"#
            + #"{"data":{"id":"v1","type":"gameCenterActivityVersions"}}},"type":"gameCenterActivityImages"}}"#)
    }
}
