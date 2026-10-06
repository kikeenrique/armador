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
    /// There is no privacy database at the legacy path, and none was found in the macOS 27 protected
    /// system container either.
    case databaseMissing(path: String)
    /// `sudo -n` refused because it needs a password: the macOS 27 container is reachable only as root.
    case passwordFreeSudoRequired(command: String)
    /// `find` over the protected container failed without printing a database.
    case containerSearchFailed(output: String)
    /// Several per-user databases were found and `tccd` has none, or more than one, of them open.
    case ambiguousContainerDatabase(candidates: [String], open: [String])
    /// The Accessibility grant was written but reading it back does not show it allowed.
    case accessibilityVerificationFailed(clientPath: String, state: MicrophoneGrantState)
    /// `killall tccd` failed for a reason other than "no matching processes".
    case tccdRestartFailed(output: String)
    /// The privacy database exists but `sqlite3` could not read or write it, with the reason it gave.
    case databaseNotAccessible(path: String, action: String, sqliteOutput: String)
    /// `sqlite3` answered, but not with a number or nothing.
    case unexpectedOutput(String)
    /// The grant was written but reading it back does not show it allowed.
    case verificationFailed(state: MicrophoneGrantState)

    public var description: String {
        switch self {
        case .unsupportedHost:
            "sim-grant-microphone only works on a Mac: the privacy database it edits exists only there."
        case let .databaseMissing(path):
            """
            there is no privacy database at \(path), and none was found in the macOS 27 protected system \
            container (\(ProtectedTCCDatabasePlan.containerBase)). Apple documents no supported way for a build \
            step to write it. The supported remedy is to answer the microphone prompt once inside the VM image \
            before it is snapshotted (on CI, the provider's image). Nothing was changed.
            """
        case let .passwordFreeSudoRequired(command):
            """
            password-free sudo is required on macOS 27; nothing changed. The per-user privacy database lives \
            in a protected system container only root can reach, and `sudo -n` refused to run without a \
            password: \(command)
            """
        case let .containerSearchFailed(output):
            """
            searching \(ProtectedTCCDatabasePlan.containerBase) for the privacy database failed: \
            \(output.trimmingCharacters(in: .whitespacesAndNewlines)). Nothing was changed.
            """
        case let .ambiguousContainerDatabase(candidates, open):
            """
            found \(candidates.count) per-user privacy databases and tccd has \(open.count) of them open, so \
            which one is live cannot be told; nothing changed. Found: \(candidates.joined(separator: ", ")). \
            Open: \(open.isEmpty ? "none" : open.joined(separator: ", ")).
            """
        case let .accessibilityVerificationFailed(clientPath, state):
            """
            the Accessibility grant for \(clientPath) was written but reading it back shows \(state.summary). \
            The prompt clicker may not be allowed to press buttons.
            """
        case let .tccdRestartFailed(output):
            """
            the grants are written but tccd could not be restarted, so it may not see them until it restarts: \
            \(output.trimmingCharacters(in: .whitespacesAndNewlines))
            """
        case let .databaseNotAccessible(path, action, sqliteOutput):
            """
            cannot \(action) the privacy database at \(path): \(sqliteOutput.trimmingCharacters(in: .whitespacesAndNewlines))
            macOS protects this file. On macOS 26 and earlier, opening it needs Full Disk Access for the app that \
            runs this command (a terminal, or the CI agent). Nothing was changed.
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
