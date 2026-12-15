//
//  RoadmapRotationError.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// Why `armador roadmap rotate` writes nothing.
public enum RoadmapRotationError: Error, Equatable, Sendable {
    /// The id is not a work id (`FEAT`/`FIX`/`TASK`/`ADR` plus four digits); exit 2.
    case invalidId(String)
    /// The board name is not a file stem, or the board file does not exist; exit 2.
    case unknownBoard(String)
    /// A file already sits at the chunk's path and is not this board's chunk for the id, so it can be
    /// neither continued nor overwritten; exit 3.
    case chunkExists(String)
    /// The board holds no movable done item and its log has no narrative; exit 3.
    case nothingToMove(String)

    /// The line printed on stderr, prefixed `roadmap rotate:`.
    public var message: String {
        let text = switch self {
        case let .invalidId(id):
            "'\(id)' is not a work id — FEAT-NNNN, FIX-NNNN, TASK-NNNN or ADR-NNNN, with no dotted task counter "
                + "(ways-of-working § Branch names and task ids)"
        case let .unknownBoard(board):
            "no board '\(board)' — give the file stem of a <board>.md in the roadmap folder"
        case let .chunkExists(path):
            "\(path) already exists and is not a rotation chunk titled for this id, so it can be neither continued "
                + "nor overwritten; use the id of the work closing now"
        case let .nothingToMove(board):
            "\(board) has no done item and no log narrative to move — nothing to rotate"
        }
        return "roadmap rotate: \(text)"
    }

    /// The process exit code.
    public var exitCode: Int32 {
        switch self {
        case .invalidId,
             .unknownBoard:
            2
        case .chunkExists,
             .nothingToMove:
            3
        }
    }
}
