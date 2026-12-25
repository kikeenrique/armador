//
//  TestPartOutcomeTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import ReleaseCore
import Testing

/// What `armador test-parts` prints and exits with: each run's console lines carry its label, each
/// run's closing line, and the group's verdict.
@Suite("test-parts — line prefixes, closing lines, the group's exit code")
struct TestPartOutcomeTests {
    @Test("every line of a run is admitted and prefixed with its label, a blank one too")
    func linePrefix() {
        // Given: the prefix of one run.
        let filter = TestPartLinePrefix(label: "UITests-iOS-iPad")

        // When/Then: lines pass, rewritten with the label in front.
        #expect(filter.admits("Test Case '-[A.B testC]' started."))
        #expect(filter.replacement(for: "Test Case '-[A.B testC]' started.")
            == "[UITests-iOS-iPad] Test Case '-[A.B testC]' started.")
        #expect(filter.replacement(for: "") == "[UITests-iOS-iPad] ")
    }

    @Test("the prefix rewrites lines as they stream through the forwarding, keeping each terminator")
    func linePrefixThroughForwarding() {
        // Given: two chunks that split a line, as a child's output arrives.
        var forwarding = ShellLineForwarding(filter: TestPartLinePrefix(label: "P"))

        // When: the chunks and the unterminated end are forwarded.
        var output = forwarding.admitted(from: Data("one\ntw".utf8))
        output += forwarding.admitted(from: Data("o\n".utf8))
        output += forwarding.admitted(from: Data("three".utf8))
        output += forwarding.admittedRemainder()

        // Then: every line, the last one included, carries the prefix once.
        #expect(String(bytes: output, encoding: .utf8) == "[P] one\n[P] two\n[P] three")
    }

    @Test("a GitHub workflow command goes on unprefixed, since GitHub reads it only at the start of its line",
          arguments: [
              LogStallAlert(label: "UITests-iOS", logPath: "build/x.log", silence: .seconds(600), lastLine: nil).annotation,
              "::error file=/repo/Suite.swift,line=12,title=Mod.Suite testX::failed",
              "::notice ::Build failed, 1 failed test"
          ])
    func workflowCommandKeepsItsLineStart(command: String) {
        // Given: the line filter of one run.
        var forwarding = ShellLineForwarding(filter: TestPartLinePrefix(label: "P"))

        // When: the child prints the command between two ordinary lines.
        let output = forwarding.admitted(from: Data("before\n\(command)\nafter\n".utf8))

        // Then: the command starts its line, and the lines around it still carry the label.
        #expect(String(bytes: output, encoding: .utf8) == "[P] before\n\(command)\n[P] after\n")
    }

    @Test("a line that holds `::` further in is prefixed like any other")
    func colonsInsideALineArePrefixed() {
        // Given: the prefix of one run.
        let filter = TestPartLinePrefix(label: "P")

        // When/Then: only a line that starts with `::` is left alone.
        #expect(filter.replacement(for: "Suite.testX::failed") == "[P] Suite.testX::failed")
    }

    @Test("a closing line says the label, the device, green or the exit code, and the wall time")
    func closingLine() {
        // Given/When/Then: a green and a red run.
        #expect(TestPartOutcome(label: "UITests-iOS-DuoCover", device: "duo-cover", exitCode: 0, wallSeconds: 461.4).line
            == "✓ UITests-iOS-DuoCover — duo-cover, green, wall 7:41")
        #expect(TestPartOutcome(label: "Snapshot", device: "iphone", exitCode: 65, wallSeconds: 5.0).line
            == "❌ Snapshot — iphone, exit 65, wall 0:05")
    }

    @Test("the group is green only when every run is; otherwise it exits with the first red run's code")
    func groupExitCode() {
        // Given: runs in file order.
        let green = TestPartOutcome(label: "A", device: "iphone", exitCode: 0, wallSeconds: 1)
        let tuistRed = TestPartOutcome(label: "B", device: "ipad", exitCode: 1, wallSeconds: 1)
        let xcodebuildRed = TestPartOutcome(label: "C", device: "duo-cover", exitCode: 65, wallSeconds: 1)

        // When/Then: all green is nil; any red is red, the first in order deciding the code.
        #expect(TestPartOutcome.exitCode(of: [green, green]) == nil)
        #expect(TestPartOutcome.exitCode(of: [green, xcodebuildRed, tuistRed]) == 65)
        #expect(TestPartOutcome.exitCode(of: [tuistRed, xcodebuildRed]) == 1)
        #expect(TestPartOutcome.exitCode(of: []) == nil)
    }
}
