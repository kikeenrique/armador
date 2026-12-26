//
//  SnapshotRecordSlice.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The platform whose references one `armador snapshot-record` records and verifies: iOS, or the one its
/// `--visionos`, `--macos` or `--tvos` flag names (ADR-0001).
///
/// A set of its own rather than `Platform`, since no slice records watchOS.
public enum SnapshotRecordSlice: CaseIterable, Sendable {
    /// The canonical iPhone, with no flag.
    case iOS
    /// `--macos`.
    case macOS
    /// `--visionos`.
    case visionOS
    /// `--tvos`.
    case tvOS

    /// The platform both passes run on.
    public var platform: Platform {
        switch self {
        case .iOS:
            .iOS
        case .macOS:
            .macOS
        case .visionOS:
            .visionOS
        case .tvOS:
            .tvOS
        }
    }

    /// What both passes' labels end with, so one slice's result bundle and log never overwrite another's.
    public var labelSuffix: String {
        switch self {
        case .iOS:
            ""
        case .macOS:
            "-macOS"
        case .visionOS:
            "-visionOS"
        case .tvOS:
            "-tvOS"
        }
    }

    /// The slice the typed flags name; iOS with none.
    ///
    /// - Throws: ``SnapshotRecordSliceError`` when more than one flag is typed.
    public static func selected(visionOS: Bool,
                                macOS: Bool,
                                tvOS: Bool) throws(SnapshotRecordSliceError) -> SnapshotRecordSlice {
        let flags: [(typed: Bool, slice: SnapshotRecordSlice)] = [
            (visionOS, .visionOS), (macOS, .macOS), (tvOS, .tvOS)
        ]
        let typed = flags.filter(\.typed).map(\.slice)
        guard typed.count <= 1 else {
            throw .severalPlatforms
        }
        return typed.first ?? .iOS
    }
}
