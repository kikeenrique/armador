//
//  TestSessionStore.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The session files in `build/`: `TestSession.json` (the current session, ``TestSession``) and
//  `TestSession-passes.json` (the noted pass verdicts, ``TestSessionPasses``). Plain `FileManager` and
//  `Data` calls, so it builds on Linux like the rest of armador.
//
//  A missing or unreadable session file reads as "no session" — the id rules then fall through to a
//  fresh id (``TestSession/resolve(environment:stored:freshID:)``). A passes file that exists but cannot
//  be read is an ERROR on append, never silently replaced: overwriting it would drop every verdict it held.
//

import Foundation

public struct TestSessionStore: Sendable {
    public let buildDir: URL

    /// `build/TestSession.json`.
    public var sessionFile: URL {
        buildDir.appendingPathComponent("TestSession.json")
    }

    /// `build/TestSession-passes.json`.
    public var passesFile: URL {
        buildDir.appendingPathComponent("TestSession-passes.json")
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

    /// Every noted pass; an empty document when the file does not exist yet.
    public func readPasses() throws -> TestSessionPasses {
        guard FileManager.default.fileExists(atPath: passesFile.path) else {
            return TestSessionPasses()
        }
        return try ArmadorJSON.decoder().decode(TestSessionPasses.self, from: Data(contentsOf: passesFile))
    }

    /// Appends one pass to a session's list and writes the file back; returns the new document.
    @discardableResult
    public func append(_ pass: TestSessionPass, session: String) throws -> TestSessionPasses {
        let passes = try readPasses().appending(pass, session: session)
        try FileManager.default.createDirectory(at: buildDir, withIntermediateDirectories: true)
        try ArmadorJSON.data(passes).write(to: passesFile, options: .atomic)
        return passes
    }
}
