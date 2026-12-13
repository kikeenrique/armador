//
//  TestSessionStartCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test-session start` — writes `build/TestSession.json`, so every `armador test` after it
//  records that id. On GitHub Actions it writes the run's own id, the one `armador test` records there
//  whatever the file says, so the two agree.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct TestSessionStartCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "start",
        abstract: "Start a test session: write build/TestSession.json (a new id, UTC start)."
    )

    func run() throws {
        let store = TestSessionStore(buildDir: ReleaseLayout.fromEnvironment().buildDir)
        let id = TestSession.ciID(environment: ProcessInfo.processInfo.environment) ?? UUID().uuidString
        try store.write(TestSession(id: id, startedAt: Date()))
        ArmadorLog.output.info("▶ session: \(id) — \(store.sessionFile.path)")
    }
}
