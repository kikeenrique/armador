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
        /// Whether this is the active display; nil in `activeDisplay` from an AXe that does not report it.
        public var active: Bool?
    }

    private enum CodingKeys: String, CodingKey {
        case hingeAngle, activeDisplay, displays
    }

    /// Degrees, 0 closed to 180 flat; nil on a simulator without a hinge.
    public var hingeAngle: Double?
    /// The display the simulator is showing.
    public var activeDisplay: Display
    /// Every display, active or not; empty from an AXe that does not list them.
    public var displays: [Display]

    /// A display that is not the active one but is lit — the iPhone Duo's state right after an erase and
    /// boot, in which `axe hinge` gives up its wait for the display
    /// (reference/gotchas.md § *After an erase and boot, the iPhone Duo can refuse to switch displays*).
    public var litInactiveDisplay: Display? {
        displays.first { $0.active == false && $0.backlight.map { $0 != "off" } == true }
    }

    /// The posture as one line for a log: `angle 180°, cover display active, backlight off`, plus
    /// `, inner display lit too` when an inactive display is lit.
    public var summary: String {
        let angle = hingeAngle.map { "angle \(Int($0.rounded()))°" } ?? "angle unreported"
        let lit = litInactiveDisplay.map { ", \($0.role) display lit too" } ?? ""
        return "\(angle), \(activeDisplay.role) display active, backlight \(activeDisplay.backlight ?? "unreported")\(lit)"
    }

    /// Decodes AXe's posture, reading a missing `displays` list as empty.
    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        hingeAngle = try container.decodeIfPresent(Double.self, forKey: .hingeAngle)
        activeDisplay = try container.decode(Display.self, forKey: .activeDisplay)
        displays = try container.decodeIfPresent([Display].self, forKey: .displays) ?? []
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
