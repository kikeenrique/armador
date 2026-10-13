//
//  ShellRunTimeoutTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore
import Testing

/// `Shell.run`'s bound (TC-75, TC-114): SIGTERM to the launched process at the deadline, SIGKILL 5 s
/// later, and a `CommandError` whose `timedOutAfter` says the bound stopped it — kept unchanged by the
/// move to swift-subprocess (TC-155).
@Suite("Shell.run timeout")
struct ShellRunTimeoutTests {
    @Test("A command still running at the deadline is terminated and throws, well before it would finish")
    func slowCommandIsTerminated() async {
        // Given: a command that would run for 30 s, bounded to half a second.
        let start = Date()

        // When: it runs with the bound.
        await #expect(throws: CommandError.self) {
            try await Shell.run("sleep", ["30"], echo: false, stream: false, timeout: 0.5)
        }

        // Then: the call came back near the bound, not after the command's own 30 s.
        #expect(Date().timeIntervalSince(start) < 10, "the timeout must stop the command")
    }

    @Test("A command stopped at the bound says so in its error; one that fails by itself does not")
    func timeoutIsDistinguishable() async {
        // Given: one command that outlives its bound and one that fails at once.
        // When: both run.
        let stopped = await #expect(throws: CommandError.self) {
            try await Shell.run("sleep", ["30"], echo: false, stream: false, timeout: 0.5)
        }
        let failed = await #expect(throws: CommandError.self) {
            try await Shell.run("false", [], echo: false, stream: false, timeout: 10)
        }

        // Then: only the stopped one carries the bound — and SIGTERM's number as its status, as
        // `Process.terminationStatus` reported it — so a caller can report a hang as a hang (TC-114).
        #expect(stopped?.timedOutAfter == 0.5)
        #expect(stopped?.exitCode == SIGTERM)
        #expect(stopped?.description.contains("stopped after") == true)
        #expect(failed?.timedOutAfter == nil)
    }

    @Test("A command that ignores SIGTERM is killed after the grace period", .timeLimit(.minutes(1)))
    func ignoredTerminateIsKilled() async {
        // Given: a shell that traps SIGTERM and keeps sleeping.
        let start = Date()

        // When: it outlives a short bound.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("sh", ["-c", "trap '' TERM; sleep 30"], echo: false, stream: false, timeout: 0.5)
        }

        // Then: SIGKILL ended it after the 5 s grace — not the command's own 30 s.
        let elapsed = Date().timeIntervalSince(start)
        #expect(error?.timedOutAfter == 0.5)
        #expect(error?.exitCode == SIGKILL)
        #expect(elapsed >= 5, "the grace period must be given before SIGKILL")
        #expect(elapsed < 20, "SIGKILL must end the command")
    }

    @Test("Output printed before the deadline is kept in the timeout's error")
    func timeoutKeepsOutput() async {
        // Given / When: a command that prints, then hangs past its bound.
        let error = await #expect(throws: CommandError.self) {
            try await Shell.run("sh", ["-c", "echo before; sleep 30"], echo: false, stream: false, timeout: 1)
        }

        // Then: what it printed reaches the caller.
        #expect(error?.output == "before\n")
    }

    @Test("A command that finishes inside the bound returns its output as usual")
    func fastCommandSucceeds() async throws {
        // Given / When: a quick command with a generous bound.
        let output = try await Shell.run("echo", ["bounded"], echo: false, stream: false, timeout: 10)

        // Then: the output is captured exactly as without a timeout.
        #expect(output == "bounded\n")
    }
}
