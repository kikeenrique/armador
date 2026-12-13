//
//  MicrophoneGrantPlan.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The pure parts of `armador sim-grant-microphone` on the legacy per-user `TCC.db` (up to macOS 26):
/// the statements it runs, how it reads the answer, and what it decides.
///
/// An undecided microphone permission for the simulator trampoline makes a visionOS simulator's
/// backboardd abort in a loop. The row written is the one GitHub's macOS runner image writes, with its
/// columns named so it survives schema changes between macOS versions. On macOS 27 the database lives
/// in a protected container instead (``ProtectedTCCDatabasePlan``). `specs/build-and-commands.md`
/// § Run, screenshot, inspect.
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
