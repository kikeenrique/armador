//
//  MicrophoneGrantPlan.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The pure parts of `armador sim-grant-microphone`: the statements it runs against the user's privacy
//  database, how it reads the answer, and what it decides. On a Mac whose microphone permission for
//  `com.apple.CoreSimulator.SimulatorTrampoline` is undecided, booting a visionOS simulator raises a
//  macOS prompt and the simulator's backboardd aborts in a loop until it is answered. GitHub's macOS
//  runner image pre-populates that row (actions/runner-images, `configure-tccdb-macos.sh`: a
//  `sqlite3` `INSERT OR IGNORE INTO access VALUES(…)` into the user's `TCC.db`, service
//  `kTCCServiceMicrophone`, client type 0 = bundle id, auth_value 2 = allowed). This plan writes the
//  same row, but names its columns so it survives the schema differences between macOS versions.
//
//  These statements serve the legacy path, up to macOS 26. Since macOS 27 the per-user database is no
//  longer there: the system moves it into a protected system container owned by `tccd`, and Apple (DTS)
//  calls TCC's on-disk layout an undocumented implementation detail — the supported routes are System
//  Settings or MDM, and for a VM, answering the prompt once and snapshotting the image. As a CI experiment
//  the owner authorized (TC-123), the command follows the database there through password-free sudo, the
//  way GitHub's macOS 27 image does: `ProtectedTCCDatabasePlan` finds it, `TCCAccessStatements` writes it.
//

import Foundation

public enum MicrophoneGrantPlan {
    /// The TCC service for the microphone.
    public static let service = "kTCCServiceMicrophone"

    /// The simulator process macOS asks the microphone question on behalf of.
    public static let client = "com.apple.CoreSimulator.SimulatorTrampoline"

    /// `client_type` 0: the client is a bundle identifier.
    public static let clientType = 0

    /// The user's privacy database, relative to the home directory — its location up to macOS 26; on
    /// macOS 27 nothing exists here.
    public static let databaseRelativePath = "Library/Application Support/com.apple.TCC/TCC.db"

    /// The same path, as shown in logs (home abbreviated, so no machine-local value is printed).
    public static let databaseDisplayPath = "~/" + databaseRelativePath

    /// The query that reads the current `auth_value`; it prints nothing when there is no row.
    public static let readStatement = """
    SELECT auth_value FROM access WHERE service = '\(service)' AND client = '\(client)' AND client_type = \(clientType);
    """

    /// The statement that writes the grant, with the values GitHub's image uses (`auth_reason` 0,
    /// `auth_version` 1, `indirect_object_identifier` `UNUSED`) and `last_modified` set to `now`.
    /// `INSERT OR REPLACE` so an existing undecided or denied row becomes allowed instead of staying put.
    public static func grantStatement(now: Date) -> String {
        """
        INSERT OR REPLACE INTO access \
        (service, client, client_type, auth_value, auth_reason, auth_version, indirect_object_identifier, last_modified) \
        VALUES ('\(service)', '\(client)', \(clientType), \(MicrophoneGrantState.allowedAuthValue), 0, 1, 'UNUSED', \
        \(Int(now.timeIntervalSince1970)));
        """
    }

    /// Read the state out of what ``readStatement`` printed.
    public static func state(fromReadOutput output: String) throws -> MicrophoneGrantState {
        let text = output.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else {
            return .absent
        }
        guard let authValue = Int(text) else {
            throw MicrophoneGrantError.unexpectedOutput(text)
        }
        return authValue == MicrophoneGrantState.allowedAuthValue ? .allowed : .notAllowed(authValue: authValue)
    }

    /// Decide what to do about `state`.
    public static func decision(for state: MicrophoneGrantState) -> MicrophoneGrantDecision {
        state == .allowed ? .alreadyAllowed : .grant
    }

    /// The `sqlite3` arguments that run `statement` against `databasePath`; reads are opened read-only.
    public static func sqliteArguments(databasePath: String, statement: String, readOnly: Bool) -> [String] {
        var arguments = ["-cmd", ".timeout 5000"]
        if readOnly {
            arguments.append("-readonly")
        }
        return arguments + [databasePath, statement]
    }
}
