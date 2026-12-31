//
//  WritingRequestLogTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Testing
@testable import ArmadorCore

@Suite("The requests game-center --apply may send")
struct WritingRequestLogTests {
    @Test("requests are counted by method and kind of resource, and picture transfers apart")
    func counts() async throws {
        // Given: some of each.
        let log = WritingRequestLog()
        try await log.admit(method: "GET", path: "/v1/apps/1/gameCenterDetail")
        try await log.admit(method: "POST", path: "/v2/gameCenterAchievements")
        try await log.admit(method: "POST", path: "/v2/gameCenterAchievements")
        try await log.admit(method: "PATCH", path: "/v2/gameCenterLeaderboardImages/9")
        try await log.admitUpload(method: "PUT", scheme: "https")

        // When: they are worded.
        let lines = await GameCenterWriteReport.requests(log.counts, uploads: log.uploads)

        // Then: each kind has its line.
        #expect(lines == [
            "Requests sent to App Store Connect:",
            "  GET apps                                    1",
            "  PATCH gameCenterLeaderboardImages           1",
            "  POST gameCenterAchievements                 2",
            "Picture transfers to the hosts it named: 1"
        ])
    }

    @Test("a deletion, a submission, a release and any write elsewhere are refused and not counted", arguments: [
        ("DELETE", "/v2/gameCenterAchievements/1"),
        ("PUT", "/v2/gameCenterAchievements/1"),
        ("POST", "/v1/reviewSubmissions"),
        ("POST", "/v1/gameCenterAchievementReleases"),
        ("POST", "/v2/gameCenterAchievementVersions"),
        ("PATCH", "/v1/gameCenterDetails/1"),
        ("PATCH", "/v1/apps/1"),
        ("PATCH", "/v2/gameCenterAchievements/1/relationships/activity"),
        (nil, "/v2/gameCenterAchievements"),
        ("POST", nil)
    ] as [(String?, String?)])
    func refused(method: String?, path: String?) async {
        // Given: a log.
        let log = WritingRequestLog()

        // When/Then: the request does not pass.
        await #expect(throws: RefusedRequestError.self) { try await log.admit(method: method, path: path) }
        #expect(await log.counts.isEmpty)
    }

    @Test("the writes of an activity pass, its links to leaderboards counted apart", arguments: [
        ("POST", "/v1/gameCenterActivities", "POST gameCenterActivities"),
        ("PATCH", "/v1/gameCenterActivities/1", "PATCH gameCenterActivities"),
        ("POST", "/v1/gameCenterActivityVersions", "POST gameCenterActivityVersions"),
        ("POST", "/v1/gameCenterActivityLocalizations", "POST gameCenterActivityLocalizations"),
        ("PATCH", "/v1/gameCenterActivityLocalizations/1", "PATCH gameCenterActivityLocalizations"),
        ("POST", "/v1/gameCenterActivityImages", "POST gameCenterActivityImages"),
        ("PATCH", "/v1/gameCenterActivityImages/1", "PATCH gameCenterActivityImages"),
        ("POST", "/v1/gameCenterActivities/1/relationships/leaderboardsV2", "POST gameCenterActivities/leaderboardsV2")
    ])
    func activities(method: String, path: String, counted: String) async throws {
        // Given: a log.
        let log = WritingRequestLog()

        // When: the request is judged.
        try await log.admit(method: method, path: path)

        // Then: it is counted under its kind.
        #expect(await log.counts == [counted: 1])
    }

    @Test("no deletion, release or other write of an activity passes", arguments: [
        ("DELETE", "/v1/gameCenterActivities/1"),
        ("DELETE", "/v1/gameCenterActivityImages/1"),
        ("DELETE", "/v1/gameCenterActivityLocalizations/1"),
        ("DELETE", "/v1/gameCenterActivities/1/relationships/leaderboardsV2"),
        ("PATCH", "/v1/gameCenterActivities/1/relationships/leaderboardsV2"),
        ("POST", "/v1/gameCenterActivities/1/relationships/leaderboards"),
        ("POST", "/v1/gameCenterActivities/1/relationships/achievementsV2"),
        ("POST", "/v1/gameCenterActivities/1/related/leaderboardsV2"),
        ("POST", "/v1/gameCenterActivities/1/relationships/leaderboardsV2/2"),
        ("POST", "/v1/gameCenterActivityVersionReleases"),
        ("PATCH", "/v1/gameCenterActivityVersions/1")
    ])
    func refusedOfActivities(method: String, path: String) async {
        // Given: a log.
        let log = WritingRequestLog()

        // When/Then: the request does not pass.
        await #expect(throws: RefusedRequestError.self) { try await log.admit(method: method, path: path) }
        #expect(await log.counts.isEmpty)
    }

    @Test("bytes go out by PUT and encrypted, or not at all", arguments: [
        ("DELETE", "https"), ("POST", "https"), ("PUT", "http"), ("PUT", nil)
    ] as [(String, String?)])
    func refusedUpload(method: String, scheme: String?) async {
        // Given: a log.
        let log = WritingRequestLog()

        // When/Then: the transfer does not pass.
        await #expect(throws: RefusedRequestError.self) { try await log.admitUpload(method: method, scheme: scheme) }
        #expect(await log.uploads == 0)
    }
}
