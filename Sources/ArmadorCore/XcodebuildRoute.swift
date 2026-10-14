//
//  XcodebuildRoute.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  How armador reaches xcodebuild, as an `--xcodebuild <route>` value: `direct` runs `xcodebuild <action> …`
//  itself; `via-tuist` runs `tuist xcodebuild <action> …`, which runs the same xcodebuild line and then
//  reports the run to Tuist. Every armador command that wraps xcodebuild in Tuist takes it (owner rule:
//  each such command supports both): `armador test` (and `snapshot-record`, which forwards it), `build`,
//  `run`, `shot`, `archive` (and `release-all`, which forwards it).
//
//  One enum, per-command defaults: each command keeps the route it took before the option existed, so a
//  command without `--xcodebuild` runs the same program as before. `armador test` defaults to ``testDefault`` (`direct`); the
//  build family and archive to ``buildDefault`` / ``archiveDefault`` (`via-tuist`). What each command does
//  with a route lives beside it: `XcodebuildRoute+Test.swift`, `XcodebuildRoute+Build.swift`,
//  `XcodebuildRoute+Archive.swift`.
//
//  The value is an option, never an environment variable (`specs/testing-strategy.md` § *Tuning flags,
//  not environment variables*): `--help` lists it and its default.
//

/// How an xcodebuild line is launched — the two values `--xcodebuild` accepts, verbatim as raw values.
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
