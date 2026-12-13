//
//  ProtectedTCCDatabaseResolution.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Which per-user privacy database in the macOS 27 protected system container `sim-grant-microphone`
/// writes, decided from what `find` and `lsof` printed (``ProtectedTCCDatabasePlan/resolve(candidates:openPaths:)``).
public enum ProtectedTCCDatabaseResolution: Equatable, Sendable {
    /// No database was found in the container.
    case none
    /// Exactly one database to write: the only one found, or the only one `tccd` has open.
    case one(path: String)
    /// Several databases were found and `tccd` has none, or more than one, of them open: writing any of
    /// them would be a guess.
    case ambiguous(candidates: [String], open: [String])
}
