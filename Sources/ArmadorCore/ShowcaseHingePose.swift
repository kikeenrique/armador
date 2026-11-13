//
//  ShowcaseHingePose.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

/// The fold pose of a foldable simulator, set with `axe hinge` before the app launches and confirmed
/// with `axe posture --json`.
public enum ShowcaseHingePose: String, CaseIterable, Sendable {
    /// Folded shut: the cover display is the active one.
    case closed
    /// Unfolded flat: the inner display is the active one.
    case open

    /// The `axe hinge` subcommand that sets the pose.
    public var axeSubcommand: String {
        switch self {
        case .closed:
            "close"
        case .open:
            "open"
        }
    }

    /// The other pose: open for closed, closed for open.
    public var opposite: ShowcaseHingePose {
        switch self {
        case .closed:
            .open
        case .open:
            .closed
        }
    }

    /// The `role` `axe posture --json` reports for the display this pose must leave active.
    public var activeDisplayRole: String {
        switch self {
        case .closed:
            "cover"
        case .open:
            "inner"
        }
    }
}
