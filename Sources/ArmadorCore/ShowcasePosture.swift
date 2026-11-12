//
//  ShowcasePosture.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

import Foundation

/// The part of `axe posture --json` that confirms a fold pose: the hinge angle and the display that is
/// active. Anything else AXe prints is ignored, so a new field does not break the read.
public struct ShowcasePosture: Decodable, Equatable, Sendable {
    /// The active display as AXe reports it.
    public struct Display: Decodable, Equatable, Sendable {
        /// `cover` or `inner` on the iPhone Duo.
        public var role: String
        /// `portrait` or `landscape` — the shape of the display's interface; nil from an AXe that
        /// does not report it.
        public var interfaceOrientation: String?
        /// The display's backlight — `activeOn` when lit, `off` when not; nil from an AXe that does not
        /// report it.
        public var backlight: String?
    }

    /// Degrees, 0 closed to 180 flat; nil on a simulator without a hinge.
    public var hingeAngle: Double?
    /// The display the simulator is showing.
    public var activeDisplay: Display

    /// The posture as one line for a log: `angle 180°, cover display active, backlight off`.
    public var summary: String {
        let angle = hingeAngle.map { "angle \(Int($0.rounded()))°" } ?? "angle unreported"
        return "\(angle), \(activeDisplay.role) display active, backlight \(activeDisplay.backlight ?? "unreported")"
    }

    /// Decodes `axe posture --json` output.
    public static func decode(_ json: String) throws -> ShowcasePosture {
        try JSONDecoder().decode(ShowcasePosture.self, from: Data(json.utf8))
    }

    /// Whether this posture is `pose`: the display the pose must leave active is the active one.
    public func matches(_ pose: ShowcaseHingePose) -> Bool {
        activeDisplay.role == pose.activeDisplayRole
    }

    /// Whether the active display's interface is `orientation`'s shape.
    public func matches(_ orientation: ShowcaseOrientation) -> Bool {
        activeDisplay.interfaceOrientation == orientation.rawValue
    }
}
