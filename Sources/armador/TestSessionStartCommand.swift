//
//  TestSessionStartCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-session start` — writes `build/TestSession.json` with a new id and its UTC start, so
//  every `armador test` after it records that id. The first line of each mise test task.
//
//  On GitHub Actions the id written is the run's own `<GITHUB_RUN_ID>-<GITHUB_RUN_ATTEMPT>-<GITHUB_JOB>`,
//  the one `armador test` records there whatever the file says — so the file and the records agree.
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
