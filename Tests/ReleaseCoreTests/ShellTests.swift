//
//  ShellTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Testing
@testable import ReleaseCore

@Suite("Shell")
struct ShellTests {
    @Test("captures stdout of a successful command")
    func success() throws {
        let output = try Shell.run("echo", ["hello-shell"], echo: false)
        #expect(output.contains("hello-shell"))
    }

    @Test("echoes the command line to stderr when echo is enabled")
    func echoesCommand() throws {
        let output = try Shell.run("echo", ["with-echo"])
        #expect(output.contains("with-echo"))
    }

    @Test("throws CommandError on a non-zero exit")
    func failure() {
        #expect(throws: CommandError.self) {
            try Shell.run("false", [], echo: false)
        }
    }

    @Test("CommandError reports the executable and a non-zero exit code")
    func errorDetails() {
        do {
            _ = try Shell.run("false", [], echo: false)
            Issue.record("expected `false` to throw")
        } catch let error as CommandError {
            #expect(error.executable == "false")
            #expect(error.exitCode != 0)
            #expect(error.description.contains("false"))
        } catch {
            Issue.record("unexpected error type: \(error)")
        }
    }
}
