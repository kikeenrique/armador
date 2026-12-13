//
//  ProcessTableEntryTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Testing

@Suite("ProcessTableEntry — reading `ps -axo pid=,ppid=,command=`")
struct ProcessTableEntryTests {
    @Test("right-aligned pid columns parse, and the command keeps its own spaces")
    func parsesRows() {
        // Given: ps output with padded pid columns and a command with arguments.
        let output = """
            1     0 /sbin/launchd
          512     1 /usr/bin/xcrun xcodebuild test -workspace /w/x/ExampleApp.xcworkspace
        """
        // When: it is parsed.
        let entries = ProcessTableEntry.parse(output)
        // Then: both rows come back whole.
        #expect(entries == [
            ProcessTableEntry(pid: 1, parentPID: 0, command: "/sbin/launchd"),
            ProcessTableEntry(
                pid: 512,
                parentPID: 1,
                command: "/usr/bin/xcrun xcodebuild test -workspace /w/x/ExampleApp.xcworkspace"
            )
        ])
    }

    @Test("a line that is not a process row is skipped")
    func skipsNoise() {
        // Given: a blank line, a header-like line and a row missing its command.
        let output = "\n  PID  PPID COMMAND\n  42  1\n  43  1 /bin/zsh\n"
        // When: it is parsed.
        let entries = ProcessTableEntry.parse(output)
        // Then: only the complete row is kept.
        #expect(entries == [ProcessTableEntry(pid: 43, parentPID: 1, command: "/bin/zsh")])
    }

    @Test("the executable name is the first word's last path component")
    func executableName() {
        // Given: a path-launched tool and a bare name.
        let pathLaunched = ProcessTableEntry(
            pid: 1,
            parentPID: 0,
            command: "/Xcode.app/Contents/Developer/usr/bin/xcodebuild test"
        )
        let bare = ProcessTableEntry(pid: 2, parentPID: 0, command: "tuist")
        // When/Then: both name the tool alone.
        #expect(pathLaunched.executableName == "xcodebuild")
        #expect(bare.executableName == "tuist")
    }
}
