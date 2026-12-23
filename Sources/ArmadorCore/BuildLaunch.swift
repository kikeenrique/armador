//
//  BuildLaunch.swift
//  Armador · ArmadorCore
//
//  Copyright © 2026 Enrique Garcia Alvarez
//  SPDX-License-Identifier: MIT · see the license file
//

import ReleaseCore

/// The program, argv, xcsift flags and output boundary of one `armador build|run|shot` build:
/// `<program> <arguments> 2>&1 | xcsift <xcsiftArguments>`.
///
/// Built by ``XcodebuildRoute/buildLaunch(for:)`` and run by `BuildLaunch+Run.swift`, so `build`,
/// `run` and `shot` cannot drift. The producer inherits armador's environment unchanged, so Tuist on
/// CI keeps its GitHub attribution.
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

    /// The line filter between the producer and xcsift: ``AssetCatalogTraitSetFilter`` on both routes,
    /// since ``xcsiftArguments`` fail the build on any warning, over the marker boundary where
    /// ``boundsOutputAtMarker`` asks for it.
    ///
    /// - Parameter letThrough: Where the lines held back are recorded.
    public func lineFilter(recordingIn letThrough: LetThroughWarnings) -> any ShellLineFilter {
        AssetCatalogTraitSetFilter(boundary: boundsOutputAtMarker ? XcodebuildOutputBoundary() : nil,
                                   recordingIn: letThrough)
    }
}
