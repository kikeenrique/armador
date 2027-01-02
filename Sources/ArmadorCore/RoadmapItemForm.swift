//
//  RoadmapItemForm.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// The form of an open item whose state asks for labelled lines. The rules are in `.armador/wow.md` § Docs.
public enum RoadmapItemForm: Sendable {
    /// An `owner` item whose headline is a question.
    case decision
    /// Any other `owner` item: an action the owner owes.
    case action
    /// A `blocked` item.
    case blocked

    /// The lines of the form, in the order the item gives them.
    public var labels: [RoadmapItemLabel] {
        switch self {
        case .decision:
            [.ifYes, .cost, .recommended]
        case .action:
            [.owed]
        case .blocked:
            [.waitsOn, .doneWhen]
        }
    }

    /// What a problem calls an item of the form.
    public var subject: String {
        switch self {
        case .decision:
            "owner question"
        case .action:
            "owner item that is no question"
        case .blocked:
            "blocked item"
        }
    }
}
