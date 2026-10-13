//
//  TestSessionNotePassCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-session note-pass <label> <verdict> <reason…>` — appends the verdict a mise task
//  decided about one of its passes to `build/TestSession-passes.json`, under the current session's id
//  (the same id `armador test` records — ``TestSession``). `test-uitests` notes its four passes with the
//  verdict and reason its summary table prints, including the INCONCLUSIVE audit pass that no exit code
//  can express.
//

import ArgumentParser
import ArmadorCore
import Foundation
import Logging
import ReleaseCore

struct TestSessionNotePassCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "note-pass",
        abstract: "Note a pass verdict for the current test session (build/TestSession-passes.json)."
    )

    @Argument(help: "The pass's `armador test --label`.")
    var label: String

    @Argument(help: "passed | failed | inconclusive.")
    var verdict: TestSessionPass.Verdict

    @Argument(parsing: .remaining, help: "Why — the words are joined with single spaces.")
    var reason: [String] = []

    func run() throws {
        let store = TestSessionStore(buildDir: ReleaseLayout.fromEnvironment().buildDir)
        let session = store.resolveSessionID(environment: ProcessInfo.processInfo.environment)
        if session.source == .fresh {
            ArmadorLog.diagnostics.warning("⚠︎ test-session: \(session.source.summary) — noted under a new id")
        }
        let pass = TestSessionPass(label: label, verdict: verdict, reason: reason.joined(separator: " "), notedAt: Date())
        try store.append(pass, session: session.id)
        ArmadorLog.output.info("▶ pass noted: \(label) \(verdict.rawValue) — session \(session.id)")
    }
}
