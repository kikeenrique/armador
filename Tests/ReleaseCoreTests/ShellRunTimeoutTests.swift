//
//  ShellRunTimeoutTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation
import ReleaseCore
import Testing

@Suite("Shell.run timeout")
struct ShellRunTimeoutTests {
    @Test("A command still running at the deadline is terminated and throws, well before it would finish")
    func slowCommandIsTerminated() {
        // Given: a command that would run for 30 s, bounded to half a second.
        let start = Date()

        // When: it runs with the bound.
        #expect(throws: CommandError.self) {
            try Shell.run("sleep", ["30"], echo: false, stream: false, timeout: 0.5)
        }

        // Then: the call came back near the bound, not after the command's own 30 s.
        #expect(Date().timeIntervalSince(start) < 10, "the timeout must stop the command")
    }

    @Test("A command that finishes inside the bound returns its output as usual")
    func fastCommandSucceeds() throws {
        // Given / When: a quick command with a generous bound.
        let output = try Shell.run("echo", ["bounded"], echo: false, stream: false, timeout: 10)

        // Then: the output is captured exactly as without a timeout.
        #expect(output == "bounded\n")
    }
}
