//
//  SimulatorDevice.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import Foundation
import ReleaseCore

/// One device line of `simctl list devices` output, parsed:
/// `    iPhone 18 Pro (<worktree>) (<udid>) (Shutdown)`, optionally followed by
/// ` (unavailable, <reason>)` when the list is unfiltered.
///
/// The NAME is everything before the ` (<udid>)` group, taken verbatim — so a name that itself
/// carries parentheses (the per-worktree suffix) stays intact, and `Clone 1 of <name>` /
/// `<name> (clone)` are simply OTHER names, never a match for `<name>`.
public struct SimulatorDevice: Equatable, Sendable {
    /// The device name exactly as `simctl` lists it.
    public let name: String
    /// The device UDID.
    public let udid: String
    /// The state group after the UDID — `Shutdown`, `Booted`, `Creating`, ….
    public let state: String
    /// The section heading the device was listed under, e.g. `iOS 26.5`.
    public let runtime: String
    /// The trailing group, when present — `unavailable, runtime profile not found …`. Nil for a
    /// device listed with no qualifier.
    public let availabilityNote: String?

    /// One-line human summary for diagnostics: `'<name>' — <udid>, <state>, <runtime>[, <note>]`.
    public var summary: String {
        var parts = [udid, state, runtime]
        if let availabilityNote {
            parts.append(availabilityNote)
        }
        return "'\(name)' — \(parts.joined(separator: ", "))"
    }

    public init(name: String, udid: String, state: String, runtime: String, availabilityNote: String? = nil) {
        self.name = name
        self.udid = udid
        self.state = state
        self.runtime = runtime
        self.availabilityNote = availabilityNote
    }
}
