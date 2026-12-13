//
//  TestSessionCommand.swift
//  Armador · armador
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  `armador test-session` — the session a mise test task opens first, so the run records of its
//  `armador test` passes carry one id; the id rules are `TestSession`'s.
//

import ArgumentParser

struct TestSessionCommand: ParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "test-session",
        abstract: "Open a test session (build/TestSession.json).",
        subcommands: [
            TestSessionStartCommand.self
        ]
    )
}
