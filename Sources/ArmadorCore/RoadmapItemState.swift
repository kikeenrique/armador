//
//  RoadmapItemState.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation

/// What an open roadmap item waits on, spelled as the tag a board writes in backticks after its
/// checkbox. The rule is `documentation/ways-of-working.md` § Roadmap item states.
///
/// `allCases` is the display order: the board rows and `armador roadmap --open` list states in it.
public enum RoadmapItemState: String, CaseIterable, Sendable {
    case ready
    case ci
    case device
    case owner
    case external
    case blocked
    case kept

    /// The state's one-line meaning, as `--open` prints it beside the group's name.
    public var meaning: String {
        switch self {
        case .ready:
            "can be done now"
        case .ci:
            "done locally, closes when a CI run confirms it"
        case .device:
            "needs a real device or a person's judgement"
        case .owner:
            "waits on the owner's decision, go, or action"
        case .external:
            "waits on Apple, Tuist, xcsift or another third party"
        case .blocked:
            "waits on another item or board"
        case .kept:
            "the owner keeps it open on purpose"
        }
    }

    /// The labels that mean something in an item of the state; none where the state asks for no form.
    public var labels: [RoadmapItemLabel] {
        switch self {
        case .owner:
            RoadmapItemForm.decision.labels + RoadmapItemForm.action.labels
        case .blocked:
            RoadmapItemForm.blocked.labels
        case .ready,
             .ci,
             .device,
             .external,
             .kept:
            []
        }
    }
}
