//
//  BuildLaunch.swift
//  Tools
//
//  Copyright © 2026 Enrique Garcia Alvarez. All rights reserved.
//

//  One build launch, fully composed: `<program> <arguments> 2>&1 | xcsift <xcsiftArguments>`, the producer
//  inheriting armador's environment unchanged, and — when ``boundsOutputAtMarker`` — xcsift reading the
//  producer's lines only up to xcodebuild's terminal marker (``XcodebuildOutputBoundary``). Built by
//  ``XcodebuildRoute/buildLaunch(for:)`` and run by `BuildLaunch+Run.swift` in the `armador` target; a plain
//  value, so the composition is unit-testable.
//
//  There is no producer environment here any more: the `GITHUB_ACTIONS` removal it carried for Tuist's
//  formatter (TC-103) was retired when the via-tuist build took `--verbose`, which bypasses that formatter.
//  Both routes' producers inherit this process's environment, so Tuist on CI keeps its GitHub attribution.
//

/// The program, argv, xcsift flags and output boundary of one `armador build|run|shot` build.
public struct BuildLaunch: Sendable, Equatable {
    /// `tuist` or `xcodebuild` — the `--xcodebuild` route's program.
    public let program: String
    /// The producer's argv.
    public let arguments: [String]
    /// The flags of the `xcsift` that reads the producer's combined output.
    public let xcsiftArguments: [String]
    /// Whether xcsift reads only up to xcodebuild's terminal marker (``XcodebuildOutputBoundary``) —
    /// `true` where the producer prints lines of its own after xcodebuild has exited (Tuist's `--verbose`).
    public let boundsOutputAtMarker: Bool

    public init(program: String, arguments: [String], xcsiftArguments: [String], boundsOutputAtMarker: Bool) {
        self.program = program
        self.arguments = arguments
        self.xcsiftArguments = xcsiftArguments
        self.boundsOutputAtMarker = boundsOutputAtMarker
    }
}
