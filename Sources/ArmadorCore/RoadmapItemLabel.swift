//
//  RoadmapItemLabel.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The label that opens a line of an open item whose state has a form: an `owner` item or a `blocked` one.
/// Which labels an item carries, and in what order, is its ``RoadmapItemForm``.
public enum RoadmapItemLabel: String, Sendable {
    case ifYes = "If yes:"
    case cost = "Cost:"
    case recommended = "Recommended:"
    case owed = "Owed:"
    case waitsOn = "Waits on:"
    case doneWhen = "Done when:"

    /// The list item a board writes for the label, as a problem shows it.
    public var form: String {
        let text = switch self {
        case .ifYes:
            "<what changes>"
        case .cost:
            "<what it takes, and from whom>"
        case .recommended:
            "yes|no, <one reason>"
        case .owed:
            "<the action, and what it unblocks>"
        case .waitsOn:
            "<the item, board, app, run or person it waits on>"
        case .doneWhen:
            "<what is seen when it closes>"
        }
        return "- *\(rawValue)* \(text)"
    }
}
