//
//  SimulatorResetDecision.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The reset `armador sim-reset` runs, from the platform and the `--full` / `--light` flags
/// (`specs/testing-strategy.md` § UI-test lane).
///
/// The light reset is the default; visionOS gets the full reset by default, because RealityKit needs a
/// factory-clean device (`reference/gotchas.md` § A "dirty" local sim degrades RealityKit orbit input to
/// near-dead). Any simulator platform other than visionOS gets the light reset, tvOS included, so a
/// platform armador models later has it with no change here.
public struct SimulatorResetDecision: Sendable, Equatable {
    /// What chose the kind.
    public enum Reason: Sendable, Equatable {
        /// The platform's default.
        case platformDefault
        /// A flag the caller typed, as typed (`--full`, `--light`).
        case flag(String)
    }

    public let platform: Platform
    public let kind: SimulatorResetKind
    public let reason: Reason

    /// Whether the companion phone gets the light reset too: a watch app's iOS app lives on the phone it
    /// pairs with, so a clean watch run needs that phone clean as well. True for watchOS, whatever the
    /// watch's own kind; the phone is never erased, since that would drop it out of the pair.
    public var resetsCompanion: Bool {
        platform == .watchOS
    }

    /// The one line the command prints before it acts: which reset, and why.
    public var line: String {
        let what = switch kind {
        case .light:
            "light reset (the scheme's apps, their privacy grants and the keychain, in place)"
        case .full:
            "full reset (shutdown, factory erase, boot)"
        }
        let why = switch reason {
        case .platformDefault:
            "the default for \(platform.rawValue)"
        case let .flag(flag):
            "forced by \(flag)"
        }
        let companion = resetsCompanion ? "; the paired phone gets the light reset" : ""
        return "▶ sim-reset: \(what) — \(why)\(companion)"
    }

    /// Decides the reset; throws when both flags are given or the platform has no simulator.
    public init(platform: Platform, full: Bool, light: Bool) throws(SimulatorResetDecisionError) {
        guard platform != .macOS else {
            throw .noSimulator(platform)
        }
        guard !(full && light) else {
            throw .bothFlags
        }
        self.platform = platform
        if full {
            kind = .full
            reason = .flag("--full")
        } else if light {
            kind = .light
            reason = .flag("--light")
        } else {
            kind = Self.defaultKind(for: platform)
            reason = .platformDefault
        }
    }

    /// The reset a platform gets when no flag is given.
    public static func defaultKind(for platform: Platform) -> SimulatorResetKind {
        platform == .visionOS ? .full : .light
    }
}
