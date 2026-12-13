//
//  TestSessionStore.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The current ``TestSession`` file in `build/`. Plain `FileManager` and `Data`, so it builds on Linux.
/// A missing or unreadable file reads as no session.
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
