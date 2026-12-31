//
//  GameCenterApplyOptionsTests.swift
//  Armador · ArmadorCommandTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArgumentParser
import Testing
@testable import armador

/// Who may run `game-center --apply` and with what. The command itself is never run here: it would write.
@Suite("Who may run game-center --apply, and how")
struct GameCenterApplyOptionsTests {
    @Test("an agent session is refused, whatever else is typed", arguments: [false, true], [false, true])
    func agentSession(isConfirmed: Bool, hasTerminal: Bool) {
        // Given: the environment Claude Code gives the commands of a session.
        let environment = ["CLAUDECODE": "1"]

        // When/Then: the run stops with status 1.
        #expect(throws: ExitCode(1)) {
            try GameCenterApply.checkMayRun(environment: environment, isConfirmed: isConfirmed, hasTerminal: hasTerminal)
        }
    }

    @Test("a run that can neither ask nor was told not to is a usage error, and the others go on")
    func terminal() throws {
        // Given/When/Then: no terminal and no --yes.
        #expect(throws: ValidationError.self) {
            try GameCenterApply.checkMayRun(environment: [:], isConfirmed: false, hasTerminal: false)
        }

        // And: with either of them.
        try GameCenterApply.checkMayRun(environment: [:], isConfirmed: true, hasTerminal: false)
        try GameCenterApply.checkMayRun(environment: [:], isConfirmed: false, hasTerminal: true)
    }

    @Test("options that do not go together are a usage error", arguments: [
        ["--apply", "--offline"], ["--yes"], ["--processing-timeout", "5"], ["--apply", "--processing-timeout=-1"]
    ])
    func usage(arguments: [String]) {
        // Given/When/Then: the command line is refused when it is read.
        #expect(throws: (any Error).self) { try GameCenterCommand.parse(arguments) }
    }

    @Test("without --apply the command only compares; with it, it asks unless told not to")
    func parsed() throws {
        // Given/When: the plain form and the writing one.
        let comparing = try GameCenterCommand.parse([])
        let writing = try GameCenterCommand.parse(["--apply", "--processing-timeout", "30"])

        // Then: neither skips the question, and only one writes.
        #expect(!comparing.apply)
        #expect(!comparing.yes)
        #expect(writing.apply)
        #expect(!writing.yes)
        #expect(writing.processingTimeout == 30)
    }
}
