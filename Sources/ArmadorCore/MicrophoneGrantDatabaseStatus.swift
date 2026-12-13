//
//  MicrophoneGrantDatabaseStatus.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What the file system says about the legacy per-user privacy database, decided before `sqlite3` runs.
///
/// On macOS 27 the legacy path is missing: the per-user `TCC.db` is in a `tccd`-owned container.
/// `sqlite3` answers "no such file" and "not allowed to open it" alike, and `FileManager.fileExists`
/// answers `false` for a file macOS refuses to show, so the decision comes from the `errno` of a plain
/// existence check.
public enum MicrophoneGrantDatabaseStatus: Equatable, Sendable {
    /// The file exists and the check could see it.
    case present
    /// The file, or a folder on its path, does not exist (`ENOENT`, `ENOTDIR`) — the macOS 27 layout.
    case missing
    /// macOS refused to say (`EPERM`, `EACCES`, or any other error): the file may exist but is protected.
    case protected(errno: Int32)

    /// Map the `errno` an existence check left behind (0 when it succeeded) to a status.
    public init(accessErrno: Int32) {
        switch accessErrno {
        case 0:
            self = .present
        case ENOENT,
             ENOTDIR:
            self = .missing
        default:
            self = .protected(errno: accessErrno)
        }
    }
}
