//
//  XcodebuildRoute.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

/// How an xcodebuild line is launched — the two values `--xcodebuild` accepts, verbatim as raw values.
///
/// Taken by every armador command that can wrap xcodebuild in Tuist (`test`, `snapshot-record`,
/// `build`, `run`, `shot`, `archive`, `release-all`), each with its own default (``testDefault``,
/// ``buildDefault``, ``archiveDefault``); what a command does with a route lives in the
/// `XcodebuildRoute+<Command>.swift` facets. `specs/build-and-commands.md` § The xcodebuild route:
/// `--xcodebuild direct|via-tuist`; the decision is ADR-0005.
///
/// A value that is not one of the raw values is refused by ArgumentParser before anything runs, through
/// `init(rawValue:)` (`XcodebuildRoute+ExpressibleByArgument.swift` in the `armador` target).
public enum XcodebuildRoute: String, Sendable, CaseIterable {
    /// `xcodebuild <action> …`, launched by armador itself — `armador test`'s default.
    case direct
    /// `tuist xcodebuild <action> …` — the same xcodebuild line, run by Tuist so it reports the run (needs
    /// a Tuist login, or a token that may create runs — `specs/build-and-commands.md` § *The xcodebuild
    /// route*). The default of `build`, `run`, `shot` and `archive`.
    case viaTuist = "via-tuist"

    /// The program this route launches: `xcodebuild`, or `tuist`.
    public var program: String {
        switch self {
        case .direct:
            "xcodebuild"
        case .viaTuist:
            "tuist"
        }
    }
}
