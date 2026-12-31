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
