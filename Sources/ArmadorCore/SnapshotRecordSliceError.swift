//
//  SnapshotRecordSliceError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// Why the platform flags of one `armador snapshot-record` name no ``SnapshotRecordSlice``.
public enum SnapshotRecordSliceError: Error, Equatable, CustomStringConvertible {
    /// More than one platform flag typed.
    case severalPlatforms

    /// The refusal, naming every flag of the choice.
    public var description: String {
        switch self {
        case .severalPlatforms:
            "pass at most one of --visionos / --macos / --tvos."
        }
    }
}
