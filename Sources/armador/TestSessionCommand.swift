//
//  TestSessionCommand.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  `armador test-session start | note-pass` — the session a mise test task opens before its
//  `armador test` passes, so the records those passes write (`build/TestRun-<label>.json`) carry one id,
//  and the verdicts the task itself decides about them. The id rules live in ``TestSession``.
//

import ArgumentParser

struct TestSessionCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-session",
        abstract: "Open a test session (build/TestSession.json) or note a pass verdict for it.",
        subcommands: [
            TestSessionStartCommand.self,
            TestSessionNotePassCommand.self
        ]
    )
}
