//
//  HelpRequestTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("HelpRequest")
struct HelpRequestTests {
    @Test("a help or version flag is seen wherever it is typed", arguments: [
        ["sim-logs", "--help"], ["run", "ios", "-h"], ["build", "-help"], ["--version"], ["status", "--help-hidden"]
    ])
    func typed(arguments: [String]) {
        // Given/When/Then: a command line that ArgumentParser answers with the help or the version.
        #expect(HelpRequest.isTyped(in: arguments))
    }

    @Test("a command line without the flag, or with it after `--`, asks for no help", arguments: [
        [], ["sim-logs"], ["run", "ios", "--", "--help"]
    ])
    func notTyped(arguments: [String]) {
        // Given/When/Then: after `--` the flag is an argument for the app, so the command runs.
        #expect(!HelpRequest.isTyped(in: arguments))
    }
}
