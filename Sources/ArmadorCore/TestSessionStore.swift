//
//  TestSessionStore.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The session file in `build/`: `TestSession.json` (the current session, ``TestSession``). Plain
//  `FileManager` and `Data` calls, so it builds on Linux like the rest of armador.
//
//  A missing or unreadable session file reads as "no session" — the id rules then fall through to a
//  fresh id (``TestSession/resolve(environment:stored:freshID:)``).
//

import Foundation

public struct TestSessionStore: Sendable {
    public let buildDir: URL

    /// `build/TestSession.json`.
    public var sessionFile: URL {
        buildDir.appendingPathComponent("TestSession.json")
    }

    public init(buildDir: URL) {
        self.buildDir = buildDir
    }

    /// The current session, or `nil` when the file is missing or unreadable.
    public func readSession() -> TestSession? {
        guard let data = try? Data(contentsOf: sessionFile) else {
            return nil
        }
        return try? ArmadorJSON.decoder().decode(TestSession.self, from: data)
    }

    /// Replaces the current session.
    public func write(_ session: TestSession) throws {
        try FileManager.default.createDirectory(at: buildDir, withIntermediateDirectories: true)
        try ArmadorJSON.data(session).write(to: sessionFile, options: .atomic)
    }

    /// The session id this run records (the rules are ``TestSession``'s).
    public func resolveSessionID(environment: [String: String],
                                 freshID: String = UUID().uuidString) -> TestSession.Resolution {
        TestSession.resolve(environment: environment, stored: readSession(), freshID: freshID)
    }
}
