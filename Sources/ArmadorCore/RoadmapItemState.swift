//
//  RoadmapItemState.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  The fixed set of state tags an OPEN roadmap item carries, in display order. The tag sits in
//  backticks right after the checkbox (`- [ ] `ready` **…**`); the rule's one home is
//  `documentation/ways-of-working.md` § Roadmap item states.
//

import Foundation

/// What an open roadmap item waits on, spelled as the tag a board writes after its checkbox.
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
}
