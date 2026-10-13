//
//  TestSessionPasses.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `build/TestSession-passes.json`: the pass verdicts mise tasks noted, keyed by session id, each
//  session's in the order they were noted. Appending never rewrites another session's entries. Pure.
//

import Foundation

public struct TestSessionPasses: Sendable, Equatable, Codable {
    public static let currentSchemaVersion = 1

    public let schemaVersion: Int
    /// Session id → that session's passes, in the order they were noted.
    public let sessions: [String: [TestSessionPass]]

    public init(sessions: [String: [TestSessionPass]] = [:]) {
        schemaVersion = Self.currentSchemaVersion
        self.sessions = sessions
    }

    /// This document with `pass` appended to `session`'s list.
    public func appending(_ pass: TestSessionPass, session: String) -> TestSessionPasses {
        var sessions = sessions
        sessions[session, default: []].append(pass)
        return TestSessionPasses(sessions: sessions)
    }

    /// One session's passes; empty for a session with none.
    public func passes(session: String) -> [TestSessionPass] {
        sessions[session] ?? []
    }
}
