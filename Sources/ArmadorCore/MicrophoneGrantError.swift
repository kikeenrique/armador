//
//  MicrophoneGrantError.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// Why `armador sim-grant-microphone` stopped. Every message says what to do, in plain words.
public enum MicrophoneGrantError: Error, CustomStringConvertible, Equatable, Sendable {
    /// The command only exists for macOS hosts.
    case unsupportedHost
    /// `sqlite3` could not read or write the privacy database, with the reason it gave.
    case databaseNotAccessible(path: String, action: String, sqliteOutput: String)
    /// `sqlite3` answered, but not with a number or nothing.
    case unexpectedOutput(String)
    /// The grant was written but reading it back does not show it allowed.
    case verificationFailed(state: MicrophoneGrantState)

    public var description: String {
        switch self {
        case .unsupportedHost:
            "sim-grant-microphone only works on a Mac: the privacy database it edits exists only there."
        case let .databaseNotAccessible(path, action, sqliteOutput):
            """
            cannot \(action) the privacy database at \(path): \(sqliteOutput.trimmingCharacters(in: .whitespacesAndNewlines))
            macOS protects this file. Opening it needs System Integrity Protection disabled or Full Disk Access \
            for the app that runs this command (a terminal, or the CI agent); a missing file or table means this \
            user has never been asked for any permission. Nothing was changed.
            """
        case let .unexpectedOutput(output):
            "sqlite3 answered \"\(output)\" where an auth_value number or nothing was expected."
        case let .verificationFailed(state):
            """
            the grant was written but reading it back shows \(state.summary). \
            Another process may have rewritten the row; the microphone prompt may still appear.
            """
        }
    }
}
