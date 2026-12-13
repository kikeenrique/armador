//
//  TCCAccessStatementsTests.swift
//  Armador · ArmadorCoreTests
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ArmadorCore
import Foundation
import Testing

/// The row `sim-grant-microphone --apply` writes on macOS 27, checked against GitHub's macOS 27 image
/// script (`configure-tccdb-macos-27.sh`): all 17 columns named, GitHub's values, the time of the write.
@Suite("TCCAccessStatements — the macOS 27 microphone row")
struct TCCAccessStatementsTests {
    static let now = Date(timeIntervalSince1970: 1_700_000_000)
    static let columnList = "(service, client, client_type, auth_value, auth_reason, auth_version, csreq, policy_id, "
        + "indirect_object_identifier_type, indirect_object_identifier, indirect_object_code_identity, flags, "
        + "last_modified, pid, pid_version, boot_uuid, last_reminded)"

    @Test("the column list is GitHub's 17, in its order")
    func columns() {
        // Given/When/Then: 17 names, first service, last last_reminded.
        #expect(TCCAccessStatements.columns.count == 17)
        #expect(TCCAccessStatements.columns.first == "service")
        #expect(TCCAccessStatements.columns.last == "last_reminded")
    }

    @Test("the microphone row is GitHub's SimulatorTrampoline row, replaced by key")
    func microphoneRow() {
        // Given/When: the statement at a fixed time.
        let statement = TCCAccessStatements.microphoneGrant(now: Self.now)

        // Then: every column named, GitHub's values, the time in both stamps.
        #expect(statement == "INSERT OR REPLACE INTO access \(Self.columnList) VALUES ("
            + "'kTCCServiceMicrophone', 'com.apple.CoreSimulator.SimulatorTrampoline', 0, 2, 0, 1, NULL, NULL, NULL, "
            + "'UNUSED', NULL, NULL, 1700000000, NULL, NULL, 'UNUSED', 1700000000);")
    }

    @Test("a quote in a value cannot break out of the SQL string")
    func quotesValue() {
        // Given: a value with a single quote.
        let value = "it's"

        // When: it is quoted as an SQL literal.
        let literal = TCCAccessStatements.quoted(value)

        // Then: the quote is doubled and the whole is wrapped in single quotes.
        #expect(literal == "'it''s'")
    }
}
