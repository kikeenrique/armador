//
//  EnvLocalPinTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("EnvLocalPin")
struct EnvLocalPinTests {
    /// The hand-authored half of a real `.env.local`: a comment block and the developer's signing
    /// team. Nothing below is allowed to disturb a byte of it.
    private static let authored = """
    # Per-developer environment — UNTRACKED, never committed.
    #
    # The signing team is account-specific.
    DEVELOPMENT_TEAM=ABCDE12345

    """

    private static let path = "/Applications/Xcode-27.0.0.app/Contents/Developer"

    @Test("an existing assignment is replaced IN PLACE, leaving every other byte alone")
    func replacesInPlace() {
        // Given: a file that already carries a pin, from an earlier install, with the developer's
        // own lines around it.
        let before = """
        # a note
        DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer
        DEVELOPMENT_TEAM=ABCDE12345

        """

        // When: a new developer directory is pinned.
        let after = EnvLocalPin.updated(contents: before, developerDirectory: Self.path)

        // Then: only that one line moved — no second assignment, no duplicated comment.
        #expect(after == """
        # a note
        DEVELOPER_DIR=\(Self.path)
        DEVELOPMENT_TEAM=ABCDE12345

        """)
    }

    @Test("a file without the assignment gains one line, preceded by the generated note")
    func appendsToExisting() {
        // Given: the file as a developer first authored it — the team only.
        // When: the pin is written for the first time.
        let after = EnvLocalPin.updated(contents: Self.authored, developerDirectory: Self.path)

        // Then: the authored text is a prefix of the result, byte for byte, and the appended pair is
        // the note plus exactly one assignment.
        #expect(after.hasPrefix(Self.authored), "the developer's own lines must survive verbatim")
        #expect(after.hasSuffix("\(EnvLocalPin.generatedComment)\nDEVELOPER_DIR=\(Self.path)\n"))
        #expect(after.components(separatedBy: "DEVELOPER_DIR=").count == 2, "exactly one assignment")
    }

    @Test("a missing file is created, note first")
    func createsWhenMissing() {
        // Given: a CI VM whose checkout has no .env.local at all.
        // When: the first `mise install` pins the Xcode.
        let after = EnvLocalPin.updated(contents: nil, developerDirectory: Self.path)

        // Then: the whole file is the generated pair.
        #expect(after == "\(EnvLocalPin.generatedComment)\nDEVELOPER_DIR=\(Self.path)\n")
    }

    @Test("an empty file is treated as a missing one")
    func createsWhenEmpty() {
        // Given/When: a zero-byte file, which carries no authored content to preserve.
        let after = EnvLocalPin.updated(contents: "", developerDirectory: Self.path)

        // Then: the same result as a missing file, rather than a leading blank line.
        #expect(after == "\(EnvLocalPin.generatedComment)\nDEVELOPER_DIR=\(Self.path)\n")
    }

    @Test("a COMMENTED-OUT assignment is not the target — it is a note, and an assignment is appended")
    func commentedAssignmentIsNotTheTarget() {
        // Given: a developer who disabled a pin by commenting it out.
        let before = """
        # DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer
        DEVELOPMENT_TEAM=ABCDE12345

        """

        // When: the pin is written.
        let after = EnvLocalPin.updated(contents: before, developerDirectory: Self.path)

        // Then: their commented line is still there, untouched, and a real assignment was appended.
        #expect(after.contains("# DEVELOPER_DIR=/Applications/Xcode-26.6.app/Contents/Developer"))
        #expect(after.hasSuffix("DEVELOPER_DIR=\(Self.path)\n"))
        #expect(after.hasPrefix(before), "the commented line and the team survive verbatim")
    }

    @Test("a file with no trailing newline keeps that shape when a line is replaced")
    func trailingNewlineIsPreservedOnReplace() {
        // Given: a file whose last line has no newline after it.
        let before = "DEVELOPMENT_TEAM=ABCDE12345\nDEVELOPER_DIR=/old"

        // When: the assignment is replaced.
        let after = EnvLocalPin.updated(contents: before, developerDirectory: Self.path)

        // Then: no newline is invented.
        #expect(after == "DEVELOPMENT_TEAM=ABCDE12345\nDEVELOPER_DIR=\(Self.path)")
    }

    @Test("an appended assignment is always newline-terminated, even onto an unterminated file")
    func appendTerminatesTheFile() {
        // Given: a file with no trailing newline and no pin.
        let before = "DEVELOPMENT_TEAM=ABCDE12345"

        // When: the pin is appended.
        let after = EnvLocalPin.updated(contents: before, developerDirectory: Self.path)

        // Then: the authored line survives and the file ends cleanly.
        #expect(after == """
        DEVELOPMENT_TEAM=ABCDE12345

        \(EnvLocalPin.generatedComment)
        DEVELOPER_DIR=\(Self.path)

        """)
    }

    @Test("writing the same value twice is a no-op — the second run changes nothing")
    func isIdempotent() {
        // Given: a file that has already been pinned once.
        let once = EnvLocalPin.updated(contents: Self.authored, developerDirectory: Self.path)

        // When: the identical pin is written again.
        let twice = EnvLocalPin.updated(contents: once, developerDirectory: Self.path)

        // Then: byte-identical, so `mise install` can run any number of times.
        #expect(twice == once)
    }

    @Test("leading whitespace still marks an assignment, a comment marker never does")
    func assignmentRecognition() {
        // Given/When/Then: the two shapes that decide whether a line is replaced.
        #expect(EnvLocalPin.isAssignment("DEVELOPER_DIR=/x"))
        #expect(EnvLocalPin.isAssignment("  DEVELOPER_DIR=/x"))
        #expect(!EnvLocalPin.isAssignment("# DEVELOPER_DIR=/x"))
        #expect(!EnvLocalPin.isAssignment("#DEVELOPER_DIR=/x"))
        #expect(!EnvLocalPin.isAssignment("DEVELOPER_DIRECTORY=/x"))
        #expect(!EnvLocalPin.isAssignment("DEVELOPMENT_TEAM=ABCDE12345"))
    }
}
