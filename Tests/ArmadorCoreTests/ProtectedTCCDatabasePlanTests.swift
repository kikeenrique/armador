//
//  ProtectedTCCDatabasePlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The pure parts of `sim-grant-microphone`'s macOS 27 path: the `sudo -n` argument vectors, reading what
/// `find` and `lsof -Fn` printed, choosing the live database, and telling a password refusal apart.
@Suite("ProtectedTCCDatabasePlan — sudo vectors, find/lsof parsing, database choice")
struct ProtectedTCCDatabasePlanTests {
    static let suffix = "/Data/Library/Application Support/com.apple.TCC/TCC.db"
    static let first = "/private/var/containers/Data/ProtectedSystem/AAAA-1111" + suffix
    static let second = "/private/var/containers/Data/ProtectedSystem/BBBB-2222" + suffix

    @Test("every sudo vector is non-interactive and names its tool by absolute path")
    func sudoVectors() {
        // Given/When: the four argument vectors.
        let vectors = [
            ProtectedTCCDatabasePlan.findArguments,
            ProtectedTCCDatabasePlan.lsofArguments,
            ProtectedTCCDatabasePlan.killTCCDArguments,
            ProtectedTCCDatabasePlan.sqliteArguments(databasePath: "db", statement: "S", readOnly: true)
        ]

        // Then: each starts with -n (never waits for a password), then an absolute executable path.
        for vector in vectors {
            #expect(vector.first == "-n", "\(vector) must be sudo -n")
            #expect(vector.dropFirst().first?.hasPrefix("/usr/") == true, "\(vector) names its tool by path")
        }
    }

    @Test("find searches the container six levels down, for files on GitHub's path pattern")
    func findVector() {
        // Given/When: the find vector.
        let arguments = ProtectedTCCDatabasePlan.findArguments

        // Then: base, depth 6..6, regular files, the TCC.db path pattern, -print.
        #expect(arguments == [
            "-n", "/usr/bin/find", "/private/var/containers/Data/ProtectedSystem",
            "-mindepth", "6", "-maxdepth", "6", "-type", "f",
            "-path", "*/Data/Library/Application Support/com.apple.TCC/TCC.db",
            "-print"
        ])
    }

    @Test("sqlite3 runs through sudo -n with the same arguments as the legacy path")
    func sqliteVector() {
        // Given/When: a read and a write vector.
        let read = ProtectedTCCDatabasePlan.sqliteArguments(databasePath: "db", statement: "S", readOnly: true)
        let write = ProtectedTCCDatabasePlan.sqliteArguments(databasePath: "db", statement: "S", readOnly: false)

        // Then: sudo -n /usr/bin/sqlite3, then the legacy arguments; only the read is read-only.
        #expect(read == ["-n", "/usr/bin/sqlite3", "-cmd", ".timeout 5000", "-readonly", "db", "S"])
        #expect(write == ["-n", "/usr/bin/sqlite3", "-cmd", ".timeout 5000", "db", "S"])
    }

    @Test("find's output yields only container database paths, sorted and unique")
    func parsesFind() {
        // Given: two databases (one twice), a permission complaint and a blank line.
        let output = """
        \(Self.second)
        find: /private/var/containers/Data/ProtectedSystem/CCCC/Data: Operation not permitted

        \(Self.first)
        \(Self.second)
        """

        // When: it is parsed.
        let paths = ProtectedTCCDatabasePlan.databasePaths(fromFindOutput: output)

        // Then: the two paths, sorted; the complaint is not a path.
        #expect(paths == [Self.first, Self.second])
    }

    @Test("an empty find output is no database")
    func parsesEmptyFind() {
        // Given/When/Then: nothing printed means nothing found.
        #expect(ProtectedTCCDatabasePlan.databasePaths(fromFindOutput: "").isEmpty)
    }

    @Test("lsof -Fn output yields the container databases tccd has open, and nothing else")
    func parsesLsof() {
        // Given: lsof field output — p/f lines, an unrelated file, the system db, and one container db.
        let output = """
        p123
        fcwd
        n/
        ftxt
        n/System/Library/PrivateFrameworks/TCC.framework/Support/tccd
        f3
        n/Library/Application Support/com.apple.TCC/TCC.db
        f4
        n\(Self.second)
        """

        // When: it is parsed.
        let open = ProtectedTCCDatabasePlan.openDatabasePaths(fromLsofOutput: output)

        // Then: only the container database.
        #expect(open == [Self.second])
    }

    @Test("no candidate resolves to none; one resolves to itself without lsof")
    func resolvesZeroAndOne() {
        // Given/When/Then: zero → none; one → it, whatever lsof said.
        #expect(ProtectedTCCDatabasePlan.resolve(candidates: [], openPaths: []) == .none)
        #expect(ProtectedTCCDatabasePlan.resolve(candidates: [Self.first], openPaths: []) == .one(path: Self.first))
    }

    @Test("several candidates resolve to the one tccd has open")
    func resolvesActive() {
        // Given: two databases, tccd has the second open.
        // When: resolved.
        let resolution = ProtectedTCCDatabasePlan.resolve(candidates: [Self.first, Self.second], openPaths: [Self.second])

        // Then: the open one.
        #expect(resolution == .one(path: Self.second))
    }

    @Test("several candidates with none or both open are ambiguous, never a guess", arguments: [
        [String](),
        [first, second]
    ])
    func resolvesAmbiguous(open: [String]) {
        // Given: two databases and an lsof answer that does not single one out.
        // When: resolved.
        let resolution = ProtectedTCCDatabasePlan.resolve(candidates: [Self.first, Self.second], openPaths: open)

        // Then: ambiguous, carrying both lists for the message.
        #expect(resolution == .ambiguous(candidates: [Self.first, Self.second], open: open))
    }

    @Test("sudo's password refusals are recognised; other failures are not", arguments: [
        ("sudo: a password is required\n", true),
        ("sudo: a terminal is required to read the password; either use the -S option", true),
        ("Error: unable to open database file", false),
        ("", false)
    ])
    func passwordRefusal(output: String, expected: Bool) {
        // Given: what sudo printed. When/Then: only a password or terminal demand is a refusal.
        #expect(ProtectedTCCDatabasePlan.isPasswordRefusal(output) == expected, "\(output.debugDescription)")
    }

    @Test("killall's 'no matching processes' is recognised as not an error")
    func noMatchingProcesses() {
        // Given/When/Then: killall's text when no tccd runs, and a real failure.
        #expect(ProtectedTCCDatabasePlan.isNoMatchingProcesses("No matching processes were found\n"))
        #expect(!ProtectedTCCDatabasePlan.isNoMatchingProcesses("killall: Operation not permitted"))
    }

    @Test("the logged command quotes arguments with spaces, quotes or globs")
    func displayCommand() {
        // Given: a vector with a plain word, a path with a space, and a statement with quotes.
        let arguments = ["-n", "/usr/bin/sqlite3", "/a b/TCC.db", "SELECT 'x';"]

        // When: it is shown.
        let line = ProtectedTCCDatabasePlan.displayCommand(arguments)

        // Then: sudo first, plain words bare, the rest in double quotes.
        #expect(line == "sudo -n /usr/bin/sqlite3 \"/a b/TCC.db\" \"SELECT 'x';\"")
    }

    @Test("the new refusals say what is needed and that nothing changed")
    func errorMessages() {
        // Given: the sudo refusal and the ambiguous-database errors.
        let sudo = MicrophoneGrantError.passwordFreeSudoRequired(command: "sudo -n /usr/bin/find …").description
        let ambiguous = MicrophoneGrantError.ambiguousContainerDatabase(candidates: [Self.first, Self.second], open: [])
            .description

        // When/Then: both say nothing changed; the sudo one names the requirement and macOS 27.
        #expect(sudo.hasPrefix("password-free sudo is required on macOS 27; nothing changed."))
        #expect(sudo.contains("sudo -n /usr/bin/find"))
        #expect(ambiguous.contains("nothing changed"))
        #expect(ambiguous.contains("Open: none"))
    }
}
