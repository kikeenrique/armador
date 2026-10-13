//
//  MicrophoneGrantDatabaseStatus.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// What the file system says about the legacy per-user privacy database, decided before `sqlite3` runs.
///
/// Since macOS 27 the per-user `TCC.db` no longer lives under `~/Library/Application Support/com.apple.TCC/`:
/// the system moves it into a protected system container owned by `tccd`, and the legacy folder is gone.
/// `sqlite3` answers both "no such file" and "not allowed to open it" with the same "unable to open database
/// file", so the command checks the path itself first. `FileManager.fileExists` is no help here — it also
/// answers `false` for a file macOS refuses to show — so the decision is made from the `errno` of a plain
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
