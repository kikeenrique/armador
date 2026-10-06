//
//  TCCAccessStatementsTests.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import ArmadorCore
import Foundation
import Testing

/// The two rows `sim-grant-microphone --apply` writes on macOS 27, checked against GitHub's macOS 27 image
/// script (`configure-tccdb-macos-27.sh`): all 17 columns named, GitHub's values, the time of the write.
@Suite("TCCAccessStatements — the macOS 27 microphone and Accessibility rows")
struct TCCAccessStatementsTests {
    static let now = Date(timeIntervalSince1970: 1_700_000_000)
    static let columnList = "(service, client, client_type, auth_value, auth_reason, auth_version, csreq, policy_id, "
        + "indirect_object_identifier_type, indirect_object_identifier, indirect_object_code_identity, flags, "
        + "last_modified, pid, pid_version, boot_uuid, last_reminded)"

    @Test("the column list is GitHub's 17, in its order")
    func columns() {
        // Given / When / Then: 17 names, first service, last last_reminded.
        #expect(TCCAccessStatements.columns.count == 17)
        #expect(TCCAccessStatements.columns.first == "service")
        #expect(TCCAccessStatements.columns.last == "last_reminded")
    }

    @Test("the microphone row is GitHub's SimulatorTrampoline row, replaced by key")
    func microphoneRow() {
        // Given / When: the statement at a fixed time.
        let statement = TCCAccessStatements.microphoneGrant(now: Self.now)

        // Then: every column named, GitHub's values, the time in both stamps.
        #expect(statement == "INSERT OR REPLACE INTO access \(Self.columnList) VALUES ("
            + "'kTCCServiceMicrophone', 'com.apple.CoreSimulator.SimulatorTrampoline', 0, 2, 0, 1, NULL, NULL, NULL, "
            + "'UNUSED', NULL, NULL, 1700000000, NULL, NULL, 'UNUSED', 1700000000);")
    }

    @Test("the Accessibility row is a path client, allowed, shaped like GitHub's /bin/bash row")
    func accessibilityRow() {
        // Given / When: the statement for an executable path.
        let statement = TCCAccessStatements.accessibilityGrant(clientPath: "/opt/ci/armador", now: Self.now)

        // Then: kTCCServiceAccessibility, client type 1, auth_value 2, flags 0.
        #expect(statement == "INSERT OR REPLACE INTO access \(Self.columnList) VALUES ("
            + "'kTCCServiceAccessibility', '/opt/ci/armador', 1, 2, 0, 1, NULL, NULL, NULL, "
            + "'UNUSED', NULL, 0, 1700000000, NULL, NULL, 'UNUSED', 1700000000);")
    }

    @Test("a quote in the executable path cannot break out of the SQL string")
    func quotesPath() {
        // Given: a path with a single quote.
        let path = "/tmp/it's/armador"

        // When: both statements that carry it are built.
        let grant = TCCAccessStatements.accessibilityGrant(clientPath: path, now: Self.now)
        let read = TCCAccessStatements.accessibilityReadStatement(clientPath: path)

        // Then: the quote is doubled in each.
        #expect(grant.contains("'/tmp/it''s/armador'"))
        #expect(read.contains("client = '/tmp/it''s/armador'"))
    }

    @Test("the Accessibility read selects auth_value for that service, path and client type")
    func accessibilityRead() {
        // Given / When: the read for a path.
        let statement = TCCAccessStatements.accessibilityReadStatement(clientPath: "/opt/ci/armador")

        // Then: filtered on all three keys; its answer parses like the microphone read.
        #expect(statement == "SELECT auth_value FROM access WHERE service = 'kTCCServiceAccessibility' "
            + "AND client = '/opt/ci/armador' AND client_type = 1;")
    }
}
