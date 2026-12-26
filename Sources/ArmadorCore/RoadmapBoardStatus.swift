//
//  RoadmapBoardStatus.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

//  A board's status is DERIVED, never stored: a board in `archive/` is shipped; one with open and
//  done items is in progress; one with only open items is planned; one with only done items that is
//  not archived is marked, because it moves to `archive/` when its work closes.
//

import Foundation

/// Where a roadmap board stands, derived from its folder and its checkbox counts.
public enum RoadmapBoardStatus: Equatable, Sendable {
    case planned
    case inProgress
    case doneUnarchived
    case shipped

    /// The one-character mark the dependency order prints before a feature.
    public var mark: String {
        switch self {
        case .shipped:
            "✓"
        case .inProgress:
            "◐"
        case .planned:
            "▫"
        case .doneUnarchived:
            "⚠"
        }
    }

    /// Derive the status: the archive first, then the counts.
    public static func derive(shipped: Bool, pending: Int, done: Int) -> RoadmapBoardStatus {
        if shipped {
            return .shipped
        }
        if pending > 0, done > 0 {
            return .inProgress
        }
        if pending > 0 {
            return .planned
        }
        return .doneUnarchived
    }
}
