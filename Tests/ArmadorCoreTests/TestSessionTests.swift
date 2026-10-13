//
//  TestSessionTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

@Suite("TestSession")
struct TestSessionTests {
    private let github = ["GITHUB_RUN_ID": "36354482191", "GITHUB_RUN_ATTEMPT": "2", "GITHUB_JOB": "ios-ui"]
    private let stored = TestSession(id: "local-session", startedAt: Date(timeIntervalSince1970: 1_790_000_000))

    /// A fresh, empty build directory under the system temporary directory, unique to one test.
    private func buildDir() throws -> URL {
        let url = FileManager.default
            .temporaryDirectory
            .appendingPathComponent("armador-session-tests-\(UUID().uuidString)")
            .appendingPathComponent("build")
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @Test("On GitHub Actions the session id is run-attempt-job, whatever the session file says")
    func ciWins() {
        // Given: GitHub's run variables and a session file left by an earlier job on the shared build/.
        // When: the id is resolved.
        let resolution = TestSession.resolve(environment: github, stored: stored, freshID: "fresh")

        // Then: the CI id wins, so a stale record can never carry this job's id.
        #expect(resolution.id == "36354482191-2-ios-ui")
        #expect(resolution.source == .ci)
    }

    @Test("Locally the session id is the session file's")
    func localFile() {
        // Given: no GitHub variables and a session file.
        // When: the id is resolved.
        let resolution = TestSession.resolve(environment: ["HOME": "/home"], stored: stored, freshID: "fresh")

        // Then: the file's id is used.
        #expect(resolution.id == "local-session" && resolution.source == .file)
    }

    @Test("With neither, the session id is a fresh one for this run alone")
    func fallback() {
        // Given: no GitHub variables and no session file — and an empty GITHUB_RUN_ID, which is not CI.
        // When: the id is resolved.
        let resolution = TestSession.resolve(environment: ["GITHUB_RUN_ID": ""], stored: nil, freshID: "fresh")

        // Then: the fresh id is used.
        #expect(resolution.id == "fresh" && resolution.source == .fresh)
    }

    @Test("start's file is read back by the store, and the store's resolution follows the same rules")
    func storeRoundTrip() throws {
        // Given: a build directory with no session file, then one written by the store.
        let store = try TestSessionStore(buildDir: buildDir())
        let before = store.resolveSessionID(environment: [:], freshID: "fresh")

        // When: a session is written and resolved again, locally and on CI.
        try store.write(stored)
        let local = store.resolveSessionID(environment: [:], freshID: "fresh")
        let onCI = store.resolveSessionID(environment: github, freshID: "fresh")

        // Then: missing → fresh, written → the file's id, CI → the CI id.
        #expect(before.source == .fresh)
        #expect(store.readSession() == stored)
        #expect(local.id == "local-session")
        #expect(onCI.id == "36354482191-2-ios-ui")
    }

    @Test("An unreadable session file reads as no session")
    func unreadableSessionFile() throws {
        // Given: a session file that is not JSON.
        let store = try TestSessionStore(buildDir: buildDir())
        try Data("not json".utf8).write(to: store.sessionFile)

        // When: it is read.
        // Then: there is no session, and resolution falls through to a fresh id.
        #expect(store.readSession() == nil)
        #expect(store.resolveSessionID(environment: [:], freshID: "fresh").source == .fresh)
    }

    @Test("note-pass appends under the session id, in order, without touching another session's passes")
    func notePassAppends() throws {
        // Given: an empty build directory and three verdicts for two sessions.
        let store = try TestSessionStore(buildDir: buildDir())
        let noted = Date(timeIntervalSince1970: 1_790_000_100)
        let audit = TestSessionPass(label: "UITests-audit",
                                    verdict: .inconclusive,
                                    reason: "1c audit: INCONCLUSIVE, 301s wall — hang",
                                    notedAt: noted)

        // When: they are appended one by one and the file is read back.
        try store.append(.init(label: "UITests-3D", verdict: .passed, reason: "1a: PASS", notedAt: noted), session: "s1")
        try store.append(.init(label: "Other", verdict: .failed, reason: "FAIL (exit 65)", notedAt: noted), session: "s0")
        try store.append(audit, session: "s1")
        let passes = try store.readPasses()

        // Then: each session holds its own passes in the order they were noted, and the document is versioned.
        #expect(passes.schemaVersion == TestSessionPasses.currentSchemaVersion)
        #expect(passes.passes(session: "s1").map(\.label) == ["UITests-3D", "UITests-audit"])
        #expect(passes.passes(session: "s1").last == audit)
        #expect(passes.passes(session: "s0").map(\.verdict) == [.failed])
        #expect(passes.passes(session: "none").isEmpty)
    }

    @Test("A passes file that cannot be read is an error on append, never silently replaced")
    func corruptPassesFileIsNotReplaced() throws {
        // Given: a passes file that is not JSON.
        let store = try TestSessionStore(buildDir: buildDir())
        try Data("not json".utf8).write(to: store.passesFile)

        // When: a pass is appended.
        // Then: the append throws, and the file is untouched.
        #expect(throws: (any Error).self) {
            try store.append(.init(label: "L", verdict: .passed, reason: "r", notedAt: Date()), session: "s")
        }
        #expect(try Data(contentsOf: store.passesFile) == Data("not json".utf8))
    }

    @Test("The three verdicts are spelled as note-pass takes them")
    func verdictSpelling() {
        // Given/When/Then: the raw values are the command-line words.
        #expect(TestSessionPass.Verdict.allCases.map(\.rawValue) == ["passed", "failed", "inconclusive"])
    }
}
