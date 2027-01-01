//
//  RoadmapOwnerLabel.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The label that opens a line of an `owner` item: three for a decision, one for an action the owner owes.
/// The rule is `.armador/wow.md` § Docs.
public enum RoadmapOwnerLabel: String, CaseIterable, Sendable {
    case ifYes = "If yes:"
    case cost = "Cost:"
    case recommended = "Recommended:"
    case owed = "Owed:"

    /// The lines of a decision, in the order the item gives them.
    public static let decision: [Self] = [.ifYes, .cost, .recommended]

    /// The line of an action the owner owes.
    public static let action: [Self] = [.owed]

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
        }
        return "- *\(rawValue)* \(text)"
    }
}
