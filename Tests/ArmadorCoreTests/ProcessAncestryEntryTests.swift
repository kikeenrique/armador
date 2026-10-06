//
//  ProcessAncestryEntryTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// Reading one `ps -o ppid=,comm=` line, as `sim-answer-microphone-prompt` does to log its process chain.
@Suite("ProcessAncestryEntry — one ps line, parent id and command")
struct ProcessAncestryEntryTests {
    @Test("a padded line yields the parent id and the whole command, spaces included")
    func parsesLine() {
        // Given: ps's right-aligned parent id and a command path with a space.
        let entry = ProcessAncestryEntry(psOutput: "  4211 /opt/ci agent/bin/agent\n")

        // When / Then: both fields, the command kept whole.
        #expect(entry == ProcessAncestryEntry(parentProcessIdentifier: 4211, command: "/opt/ci agent/bin/agent"))
    }

    @Test("an empty or malformed answer is nil (the process is gone)", arguments: ["", "\n", "abc /bin/zsh", "  12  "])
    func rejectsMalformed(output: String) {
        // Given: what ps printed for a vanished process, or junk. When / Then: no entry.
        #expect(ProcessAncestryEntry(psOutput: output) == nil, "\(output.debugDescription)")
    }
}
