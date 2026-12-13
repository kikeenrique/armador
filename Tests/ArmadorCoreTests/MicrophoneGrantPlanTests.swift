//
//  MicrophoneGrantPlanTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The pure parts of `armador sim-grant-microphone`: the statements, the reading of `sqlite3`'s answer and
/// the decision — the row GitHub's runner image writes, named by column instead of by position.
@Suite("MicrophoneGrantPlan — statements, state parsing, decision")
struct MicrophoneGrantPlanTests {
    @Test("the grant statement names its columns and carries GitHub's values for the simulator trampoline")
    func grantStatementValues() {
        // Given: a fixed clock.
        let now = Date(timeIntervalSince1970: 1_700_000_000)

        // When: the statement is built.
        let statement = MicrophoneGrantPlan.grantStatement(now: now)

        // Then: it replaces by key, names columns, and writes service, client, bundle-id type, allowed, UNUSED.
        #expect(statement.hasPrefix("INSERT OR REPLACE INTO access (service, client, client_type, auth_value,"),
                "columns are named so the macOS-version schema differences do not matter")
        let values = "VALUES ('kTCCServiceMicrophone', 'com.apple.CoreSimulator.SimulatorTrampoline', "
            + "0, 2, 0, 1, 'UNUSED', 1700000000);"
        #expect(statement.contains(values), "the values are GitHub's: client_type 0, auth_value 2, auth_reason 0, auth_version 1")
    }

    @Test("the read statement selects auth_value for exactly that service and client")
    func readStatementKey() {
        // Given/When: the read statement.
        let statement = MicrophoneGrantPlan.readStatement

        // Then: it filters on service, client and client type.
        #expect(statement.contains("SELECT auth_value FROM access WHERE service = 'kTCCServiceMicrophone'"))
        #expect(statement.contains("client = 'com.apple.CoreSimulator.SimulatorTrampoline' AND client_type = 0"))
    }

    @Test("sqlite3's answer becomes a state", arguments: [
        ("", MicrophoneGrantState.absent),
        ("\n", MicrophoneGrantState.absent),
        ("2\n", MicrophoneGrantState.allowed),
        ("0\n", MicrophoneGrantState.notAllowed(authValue: 0)),
        ("1", MicrophoneGrantState.notAllowed(authValue: 1))
    ])
    func parsesState(output: String, expected: MicrophoneGrantState) throws {
        // Given: what sqlite3 printed. When: it is parsed.
        let state = try MicrophoneGrantPlan.state(fromReadOutput: output)

        // Then: no row is absent, 2 is allowed, anything else is not allowed.
        #expect(state == expected, "\(output.debugDescription) should read as \(expected)")
    }

    @Test("an answer that is not a number is an error, never a guess")
    func rejectsGarbage() {
        // Given: sqlite3 printed words. When/Then: parsing throws, naming them.
        #expect(throws: MicrophoneGrantError.unexpectedOutput("Error: nope")) {
            try MicrophoneGrantPlan.state(fromReadOutput: "Error: nope\n")
        }
    }

    @Test("only a state other than allowed grants")
    func decisions() {
        // Given/When/Then: allowed is left alone; absent, denied and unknown are granted.
        #expect(MicrophoneGrantPlan.decision(for: .allowed) == .alreadyAllowed)
        #expect(MicrophoneGrantPlan.decision(for: .absent) == .grant)
        #expect(MicrophoneGrantPlan.decision(for: .notAllowed(authValue: 0)) == .grant)
        #expect(MicrophoneGrantPlan.decision(for: .notAllowed(authValue: 1)) == .grant)
    }

    @Test("reads open the database read-only, writes do not, both wait for a lock")
    func sqliteArguments() {
        // Given/When: the arguments for a read and for a write.
        let read = MicrophoneGrantPlan.sqliteArguments(databasePath: "db", statement: "S", readOnly: true)
        let write = MicrophoneGrantPlan.sqliteArguments(databasePath: "db", statement: "S", readOnly: false)

        // Then: only the read carries -readonly; the database and statement come last.
        #expect(read == ["-cmd", ".timeout 5000", "-readonly", "db", "S"])
        #expect(write == ["-cmd", ".timeout 5000", "db", "S"])
    }

    @Test("a refusal message says what to do and carries no ticket id or user path")
    func errorMessage() {
        // Given: sqlite3 refused the file.
        let error = MicrophoneGrantError.databaseNotAccessible(
            path: MicrophoneGrantPlan.databaseDisplayPath,
            action: "write to",
            sqliteOutput: "Error: authorization denied\n"
        )

        // When: it is described.
        let text = error.description

        // Then: it quotes sqlite3, names the remedy and the unchanged state, and does not blame SIP.
        #expect(text.contains("authorization denied"))
        #expect(text.contains("Full Disk Access"))
        #expect(text.contains("macOS 26 and earlier"))
        #expect(text.contains("Nothing was changed."))
        #expect(!text.contains("System Integrity Protection"), "SIP is not why the file cannot be opened")
        #expect(!text.contains("TC-"))
        #expect(!text.contains("/Users/"))
    }

    @Test("the errno of the existence check decides the database status", arguments: [
        (Int32(0), MicrophoneGrantDatabaseStatus.present),
        (ENOENT, MicrophoneGrantDatabaseStatus.missing),
        (ENOTDIR, MicrophoneGrantDatabaseStatus.missing),
        (EPERM, MicrophoneGrantDatabaseStatus.protected(errno: EPERM)),
        (EACCES, MicrophoneGrantDatabaseStatus.protected(errno: EACCES))
    ])
    func databaseStatus(accessErrno: Int32, expected: MicrophoneGrantDatabaseStatus) {
        // Given: the errno an access(2) check on the legacy path left behind (0 when the file was found).
        // When: it is mapped.
        let status = MicrophoneGrantDatabaseStatus(accessErrno: accessErrno)

        // Then: found is present, no such file is missing, a refusal is protected — never conflated.
        #expect(status == expected, "errno \(accessErrno) should map to \(expected)")
    }

    @Test("a missing database names macOS 27, the supported remedy, and that nothing changed")
    func missingDatabaseMessage() {
        // Given: the legacy privacy database does not exist (the macOS 27 layout).
        let error = MicrophoneGrantError.databaseMissing(path: MicrophoneGrantPlan.databaseDisplayPath)

        // When: it is described.
        let text = error.description

        // Then: it names the path, the container searched, the VM-image remedy and the unchanged state.
        #expect(text.contains(MicrophoneGrantPlan.databaseDisplayPath))
        #expect(text.contains("macOS 27"))
        #expect(text.contains(ProtectedTCCDatabasePlan.containerBase), "the container was searched too")
        #expect(text.contains("snapshotted"))
        #expect(text.contains("Nothing was changed."))
        #expect(!text.contains("/Users/"))
    }
}
